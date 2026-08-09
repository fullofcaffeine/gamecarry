package gamecarry.ops.generate;

/** Explicit source-entry kind. V1 admits only regular files. **/
enum ReleaseEntryKind {
	File;
	Directory;
	SymbolicLink;
	HardLink;
	SpecialFile;
}
