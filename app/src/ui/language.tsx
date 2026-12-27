import React from 'react';
import { lang, LANGUAGES } from '../core/lang';
import { use } from '../core/store';
import { ChoiceChip, Row } from './base';

/** English · हिन्दी · मराठी, each in its own script, so everyone finds theirs. */
export const LanguagePicker = ({ center }: { center?: boolean }) => { const now = use(lang).code; return <Row wrap gap={8} style={center && { justifyContent: 'center' }}>{LANGUAGES.map((l) => <ChoiceChip key={l.value} testID={'lang-' + l.value} label={l.label} on={l.value === now} onPress={() => lang.set(l.value)} />)}</Row>; };
