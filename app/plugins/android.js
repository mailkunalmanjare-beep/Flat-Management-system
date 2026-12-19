// Port of mobile_app/android/app/build.gradle.kts and data_extraction_rules.xml: the upload key, and no copy of the signed-in session to a backup or another phone.
const fs = require('fs'), path = require('path');
const { withAndroidManifest, withAppBuildGradle, withDangerousMod } = require('expo/config-plugins');

const SIGNING = `
// The upload key for Google Play lives outside the repo: key.properties and the .jks it names.
def roomsKeys = file(System.getenv("ROOMSONE_KEYS") ?: "D:/dev/keys")
def roomsKey = new Properties()
def roomsKeyFile = new File(roomsKeys, "key.properties")
if (roomsKeyFile.exists()) roomsKeyFile.withInputStream { roomsKey.load(it) }
gradle.taskGraph.whenReady { g ->
    if (!roomsKeyFile.exists() && g.allTasks.any { it.project == project && it.name in ["assembleRelease", "bundleRelease"] }) throw new GradleException("No upload key: \${roomsKeyFile} is missing. See app/README.md.")
}
`;
const RULES = `<?xml version="1.0" encoding="utf-8"?>
<data-extraction-rules>
${['cloud-backup', 'device-transfer'].map((k) => `  <${k}>\n${['root', 'file', 'database', 'sharedpref', 'external'].map((d) => `    <exclude domain="${d}" />`).join('\n')}\n  </${k}>`).join('\n')}
</data-extraction-rules>
`;
const replace = (s, from, to) => { if (!from.test(s)) throw new Error('plugins/android.js: build.gradle changed, not found: ' + from); return s.replace(from, to); };

module.exports = (config) => {
  config = withAppBuildGradle(config, (c) => {
    let s = c.modResults.contents;
    s = replace(s, /\nandroid \{/, () => `${SIGNING}\nandroid {`);
    s = replace(s, /signingConfigs \{/, () => `signingConfigs {
        release {
            if (roomsKeyFile.exists()) {
                storeFile new File(roomsKeys, roomsKey.getProperty("storeFile"))
                storePassword roomsKey.getProperty("storePassword")
                keyAlias roomsKey.getProperty("keyAlias")
                keyPassword roomsKey.getProperty("keyPassword")
            }
        }`);
    // Windows allows 260 characters in a path; the native build shortens its file names above this length
    s = replace(s, /defaultConfig \{/, () => 'defaultConfig {\n        externalNativeBuild { cmake { arguments "-DCMAKE_OBJECT_PATH_MAX=180" } }');
    // never the debug key: Google Play refuses it
    s = replace(s, /(buildTypes \{[\s\S]*?release \{[\s\S]*?)signingConfig signingConfigs\.debug/, (_, a) => a + 'signingConfig signingConfigs.release');
    c.modResults.contents = s;
    return c;
  });
  config = withAndroidManifest(config, (c) => {
    Object.assign(c.modResults.manifest.application[0].$, { 'android:dataExtractionRules': '@xml/data_extraction_rules', 'android:fullBackupContent': 'false' });
    return c;
  });
  return withDangerousMod(config, ['android', (c) => {
    const dir = path.join(c.modRequest.platformProjectRoot, 'app/src/main/res/xml');
    fs.mkdirSync(dir, { recursive: true });
    fs.writeFileSync(path.join(dir, 'data_extraction_rules.xml'), RULES);
    return c;
  }]);
};
