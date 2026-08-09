package gamecarry.ops.cml;

/** Describes an application's real composition role without inventing a server process. **/
enum abstract ApplicationKind(String) to String {
	var StaticWeb = "static-web";
	var WebRendererProof = "web-renderer-proof";
	var LocalCli = "local-cli";
}
