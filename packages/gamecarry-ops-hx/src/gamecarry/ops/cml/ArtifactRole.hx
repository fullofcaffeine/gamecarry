package gamecarry.ops.cml;

/** Names the immutable output a build is expected to produce, not a built or deployed fact. **/
enum abstract ArtifactRole(String) to String {
	var StaticSiteRelease = "static-site-release";
	var RendererProofBundle = "renderer-proof-bundle";
	var CliPackage = "cli-package";
}
