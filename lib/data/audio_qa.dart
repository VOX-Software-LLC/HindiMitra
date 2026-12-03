/// Bundled audio clips that failed listening QA (see docs/qa/). Until a
/// re-recorded clip is added, these texts are spoken with the device's Hindi
/// voice when one is installed, and fall back to the bundled clip otherwise.
///
/// letter_v01 — अ (reported as the "3T" item: the clip does not sound like
/// the short vowel /ə/ "a" as in "about").
/// letter_v05 — उ: the letter clip says "oo" (the long vowel) instead of the
/// short "u" as in "put". Its example clip ("उ से उल्लू") is correct and is still used.
const audioClipsFailedQa = <String>{'letter_v01', 'letter_v05'};

