// The one place the version number lives in code.
//
// `moon.mod` carries the same value for the registry; a release bumps both.
// Keeping it here means the CLI, the docs and any embedder read the same string.

///|
/// The Fus version, without a leading `v`.
pub let version : String = "0.1.10"
