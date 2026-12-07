package com.flatapp.property;

import java.time.Instant;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import java.util.TreeSet;
import java.util.UUID;

import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.flatapp.common.ApiException;
import com.flatapp.common.Tenant;
import com.flatapp.platform.OrganizationService;

/**
 * Writes for properties, blocks and flats (P1-PROP-01..05). Lists are read by the apps
 * straight from the Supabase Data API under RLS (ADR-012), so there are no GET list endpoints.
 * Every lookup is scoped by the caller's org: another org's id is a plain 404 (rule 3).
 */
@Service
public class PropertyService {

	private static final Set<String> ADMIN_STATUSES = Set.of("VACANT", "MAINTENANCE");

	private final PropertyRepository properties;
	private final BlockRepository blocks;
	private final FlatRepository flats;
	private final OrganizationService organizations;

	PropertyService(PropertyRepository properties, BlockRepository blocks, FlatRepository flats,
			OrganizationService organizations) {
		this.properties = properties;
		this.blocks = blocks;
		this.flats = flats;
		this.organizations = organizations;
	}

	// --- properties -------------------------------------------------------------

	@Transactional
	public UUID createProperty(Tenant t, PropertyController.PropertyRequest req) {
		return properties.save(new Property(t.orgId(), t.userId(), req)).id;
	}

	@Transactional
	public void updateProperty(Tenant t, UUID id, PropertyController.PropertyRequest req) {
		property(t, id).update(req);
	}

	@Transactional
	public void archiveProperty(Tenant t, UUID id) {
		Property p = property(t, id);
		if (flats.countLive(t.orgId(), id) > 0) {
			throw new ApiException(HttpStatus.CONFLICT, "PROPERTY_HAS_FLATS", "Archive this property's flats first");
		}
		p.deletedAt = Instant.now();
	}

	@Transactional
	public UUID createBlock(Tenant t, UUID propertyId, String name) {
		property(t, propertyId);
		if (blocks.existsLive(propertyId, name.trim())) {
			throw new ApiException(HttpStatus.CONFLICT, "BLOCK_NAME_TAKEN", "This property already has a block with that name", "name");
		}
		return saveUnique(() -> blocks.saveAndFlush(new Block(t.orgId(), propertyId, name)).id, "BLOCK_NAME_TAKEN", "name");
	}

	@Transactional
	public void renameBlock(Tenant t, UUID id, String name) {
		Block b = block(t, id);
		String trimmed = name.trim();
		if (blocks.existsLiveOther(b.propertyId, trimmed, id)) {
			throw new ApiException(HttpStatus.CONFLICT, "BLOCK_NAME_TAKEN", "This property already has a block with that name", "name");
		}
		b.name = trimmed;
		saveUnique(() -> blocks.saveAndFlush(b).id, "BLOCK_NAME_TAKEN", "name");
	}

	/** The block and all its flats, unless a flat has a tenant (same rule as {@link #archiveFlat}); returns how many flats went. */
	@Transactional
	public int deleteBlock(Tenant t, UUID id) {
		Block b = block(t, id);
		List<Flat> inside = flats.findLiveInBlock(t.orgId(), id);
		String occupied = inside.stream().filter(f -> "OCCUPIED".equals(f.status)).map(f -> f.number).sorted().collect(java.util.stream.Collectors.joining(", "));
		if (!occupied.isEmpty()) {
			throw new ApiException(HttpStatus.CONFLICT, "BLOCK_HAS_TENANTS", "End the leases of these flats first: " + occupied);
		}
		Instant now = Instant.now();
		inside.forEach(f -> f.deletedAt = now);
		b.deletedAt = now;
		return inside.size();
	}

	/** Import helper: the live block with this name, created if missing. */
	@Transactional
	public UUID blockIdFor(Tenant t, UUID propertyId, String name) {
		return blocks.findLiveId(propertyId, name.trim()).orElseGet(() -> createBlock(t, propertyId, name));
	}

	@Transactional(readOnly = true)
	public void requireProperty(Tenant t, UUID id) {
		property(t, id);
	}

	// --- flats -----------------------------------------------------------------

	@Transactional
	public UUID createFlat(Tenant t, PropertyController.FlatRequest req) {
		property(t, req.propertyId());
		requireRoom(t, 1);
		Flat f = new Flat(t.orgId(), req.propertyId(), t.userId());
		apply(t, f, req);
		return saveUnique(() -> flats.saveAndFlush(f).id, "FLAT_NUMBER_TAKEN", "number");
	}

	/** P1-PROP-09: many flats in one transaction; any problem saves none of them. */
	@Transactional
	public int createFlats(Tenant t, UUID propertyId, PropertyController.FlatsRequest req) {
		property(t, propertyId);
		boolean newBlock = req.newBlockName() != null && !req.newBlockName().isBlank();
		if (newBlock && req.blockId() != null) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "BLOCK_AMBIGUOUS", "Choose a block or name a new one, not both", "newBlockName");
		}
		if (req.blockId() != null && !blocks.existsInProperty(t.orgId(), propertyId, req.blockId())) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "BLOCK_NOT_IN_PROPERTY", "Choose a block of this property", "blockId");
		}
		requireRoom(t, req.flats().size());
		UUID blockId = newBlock ? blockIdFor(t, propertyId, req.newBlockName()) : req.blockId();

		Set<String> numbers = new HashSet<>();
		Set<String> clashes = new TreeSet<>();
		List<Flat> rows = new ArrayList<>();
		for (PropertyController.NewFlat n : req.flats()) {
			Flat f = new Flat(t.orgId(), propertyId, t.userId());
			f.blockId = blockId;
			f.number = n.number().trim().toUpperCase();
			f.floor = n.floor();
			f.type = n.type();
			if (!numbers.add(f.number)) {
				clashes.add(f.number);
			}
			rows.add(f);
		}
		clashes.addAll(flats.takenNumbers(propertyId, blockId, numbers));
		if (!clashes.isEmpty()) {
			throw new ApiException(HttpStatus.CONFLICT, "FLAT_NUMBER_TAKEN",
					"These flat numbers are already used here: " + String.join(", ", clashes), "flats");
		}
		saveUnique(() -> {
			flats.saveAllAndFlush(rows);
			return blockId;
		}, "FLAT_NUMBER_TAKEN", "flats");
		return rows.size();
	}

	@Transactional
	public void updateFlat(Tenant t, UUID id, PropertyController.FlatRequest req) {
		Flat f = flat(t, id);
		if (!f.propertyId.equals(req.propertyId())) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "PROPERTY_CHANGE_NOT_ALLOWED", "A flat cannot move to another property", "propertyId");
		}
		apply(t, f, req);
		if (req.status() != null && !req.status().equals(f.status)) {
			if (!ADMIN_STATUSES.contains(req.status()) || "OCCUPIED".equals(f.status)) {
				throw new ApiException(HttpStatus.CONFLICT, "STATUS_SET_BY_LEASE",
						"Occupied is set by an active lease and cannot be changed here", "status");
			}
			f.status = req.status();
		}
		saveUnique(() -> flats.saveAndFlush(f).id, "FLAT_NUMBER_TAKEN", "number");
	}

	@Transactional
	public void archiveFlat(Tenant t, UUID id) {
		Flat f = flat(t, id);
		// P1-PROP AC "a flat with an active lease cannot be archived": until leases exist, OCCUPIED stands for it.
		if ("OCCUPIED".equals(f.status)) {
			throw new ApiException(HttpStatus.CONFLICT, "FLAT_HAS_ACTIVE_LEASE", "End the lease before archiving this flat");
		}
		f.deletedAt = Instant.now();
	}

	/** P1-NOT-04: due reminders on/off for one flat, and its own reminder days (null = the organization's). */
	@Transactional
	public void setReminders(Tenant t, UUID id, boolean enabled, java.util.List<Integer> offsets) {
		Flat f = flat(t, id);
		f.remindersEnabled = enabled;
		f.reminderOffsets = offsets == null || offsets.isEmpty() ? null : offsets.stream().distinct().sorted().toArray(Integer[]::new);
	}

	// --- for other modules (occupant, billing, payment, notice) ------------------

	/** What other modules may know about a flat. */
	public record FlatInfo(UUID id, UUID propertyId, String propertyName, String blockName, String number, String type,
			java.math.BigDecimal areaSqft, String status, boolean remindersEnabled, java.util.List<Integer> reminderOffsets) {

		/** "A-101 · Sunrise Towers" for PDFs and messages. */
		public String label() {
			return number + (propertyName == null ? "" : " · " + propertyName);
		}
	}

	/** Live flat of the org, else 404 (rule 3). */
	@Transactional(readOnly = true)
	public FlatInfo flatInfo(UUID orgId, UUID flatId) {
		Flat f = flats.findLive(flatId, orgId).orElseThrow(() -> ApiException.notFound("Flat"));
		String propertyName = properties.findById(f.propertyId).map(p -> p.name).orElse(null);
		String blockName = f.blockId == null ? null : blocks.findById(f.blockId).map(b -> b.name).orElse(null);
		return new FlatInfo(f.id, f.propertyId, propertyName, blockName, f.number, f.type, f.areaSqft, f.status,
				f.remindersEnabled, f.reminderOffsets == null ? null : java.util.List.of(f.reminderOffsets));
	}

	/** Live property of the org, else 404. */
	@Transactional(readOnly = true)
	public void requireProperty(UUID orgId, UUID propertyId) {
		properties.findLive(propertyId, orgId).orElseThrow(() -> ApiException.notFound("Property"));
	}

	/** Ids of the org's live flats, optionally of one property (notices). */
	@Transactional(readOnly = true)
	public java.util.List<UUID> flatIds(UUID orgId, UUID propertyId) {
		return flats.liveIds(orgId, propertyId);
	}

	/** P1-PROP-05: an active lease sets OCCUPIED; ending it sets VACANT. Joins the caller's transaction. */
	@Transactional
	public void setOccupied(UUID orgId, UUID flatId, boolean occupied) {
		Flat f = flats.findLive(flatId, orgId).orElseThrow(() -> ApiException.notFound("Flat"));
		if (occupied && "MAINTENANCE".equals(f.status)) {
			throw new ApiException(HttpStatus.CONFLICT, "FLAT_UNDER_MAINTENANCE", "Set the flat to Vacant before adding a lease");
		}
		f.status = occupied ? "OCCUPIED" : "VACANT";
	}

	// --- helpers ---------------------------------------------------------------

	// ponytail: count-then-insert can let two parallel requests pass the limit; fine for a soft plan limit.
	private void requireRoom(Tenant t, int adding) {
		Optional<Integer> max = organizations.maxFlats(t.orgId());
		if (max.isPresent() && flats.countLiveInOrg(t.orgId()) + adding > max.get()) {
			throw new ApiException(HttpStatus.FORBIDDEN, "PLAN_FLAT_LIMIT",
					"Your plan allows " + max.get() + " flats. Upgrade your plan to add more.");
		}
	}

	private void apply(Tenant t, Flat f, PropertyController.FlatRequest req) {
		if (req.blockId() != null && !blocks.existsInProperty(t.orgId(), req.propertyId(), req.blockId())) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "BLOCK_NOT_IN_PROPERTY", "Choose a block of this property", "blockId");
		}
		f.blockId = req.blockId();
		f.number = req.number().trim().toUpperCase();
		f.floor = req.floor();
		f.type = req.type();
		f.areaSqft = req.areaSqft();
		if (flats.numberTaken(f.propertyId, f.blockId, f.number, f.id)) {
			throw new ApiException(HttpStatus.CONFLICT, "FLAT_NUMBER_TAKEN", "Flat " + f.number + " already exists here", "number");
		}
	}

	private Property property(Tenant t, UUID id) {
		return properties.findLive(id, t.orgId()).orElseThrow(() -> ApiException.notFound("Property"));
	}

	private Block block(Tenant t, UUID id) {
		return blocks.findLive(id, t.orgId()).orElseThrow(() -> ApiException.notFound("Block"));
	}

	private Flat flat(Tenant t, UUID id) {
		return flats.findLive(id, t.orgId()).orElseThrow(() -> ApiException.notFound("Flat"));
	}

	/** Unique indexes are the real guard; a race that slips past the pre-check becomes the same 409. */
	private static UUID saveUnique(java.util.function.Supplier<UUID> save, String code, String field) {
		try {
			return save.get();
		}
		catch (DataIntegrityViolationException e) {
			throw new ApiException(HttpStatus.CONFLICT, code, "This value is already used", field);
		}
	}

}

interface PropertyRepository extends JpaRepository<Property, UUID> {

	@Query("select p from Property p where p.id = :id and p.orgId = :orgId and p.deletedAt is null")
	Optional<Property> findLive(UUID id, UUID orgId);

}

interface BlockRepository extends JpaRepository<Block, UUID> {

	@Query("select count(b) > 0 from Block b where b.propertyId = :propertyId and b.name = :name and b.deletedAt is null")
	boolean existsLive(UUID propertyId, String name);

	@Query("select b.id from Block b where b.propertyId = :propertyId and b.name = :name and b.deletedAt is null")
	Optional<UUID> findLiveId(UUID propertyId, String name);

	@Query("select b from Block b where b.id = :id and b.orgId = :orgId and b.deletedAt is null")
	Optional<Block> findLive(UUID id, UUID orgId);

	@Query("""
			select count(b) > 0 from Block b
			where b.propertyId = :propertyId and b.name = :name and b.id <> :selfId and b.deletedAt is null""")
	boolean existsLiveOther(UUID propertyId, String name, UUID selfId);

	@Query("""
			select count(b) > 0 from Block b
			where b.id = :blockId and b.propertyId = :propertyId and b.orgId = :orgId and b.deletedAt is null""")
	boolean existsInProperty(UUID orgId, UUID propertyId, UUID blockId);

}

interface FlatRepository extends JpaRepository<Flat, UUID> {

	@Query("select f from Flat f where f.id = :id and f.orgId = :orgId and f.deletedAt is null")
	Optional<Flat> findLive(UUID id, UUID orgId);

	@Query("select count(f) from Flat f where f.orgId = :orgId and f.propertyId = :propertyId and f.deletedAt is null")
	long countLive(UUID orgId, UUID propertyId);

	@Query("select count(f) from Flat f where f.orgId = :orgId and f.deletedAt is null")
	long countLiveInOrg(UUID orgId);

	@Query("select f from Flat f where f.orgId = :orgId and f.blockId = :blockId and f.deletedAt is null")
	java.util.List<Flat> findLiveInBlock(UUID orgId, UUID blockId);

	@Query("select f.id from Flat f where f.orgId = :orgId and f.deletedAt is null and (:propertyId is null or f.propertyId = :propertyId)")
	java.util.List<UUID> liveIds(UUID orgId, UUID propertyId);

	@Query("""
			select count(f) > 0 from Flat f
			where f.propertyId = :propertyId and f.number = :number and f.deletedAt is null and f.id <> :selfId
			  and ((:blockId is null and f.blockId is null) or f.blockId = :blockId)""")
	boolean numberTaken(UUID propertyId, UUID blockId, String number, UUID selfId);

	@Query("""
			select f.number from Flat f
			where f.propertyId = :propertyId and f.number in :numbers and f.deletedAt is null
			  and ((:blockId is null and f.blockId is null) or f.blockId = :blockId)""")
	List<String> takenNumbers(UUID propertyId, UUID blockId, Set<String> numbers);

}
