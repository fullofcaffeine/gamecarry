package gamecarry.ops.generate;

import gamecarry.ops.generate.GenerationSupport.digestBytes;
import haxe.io.Bytes;

/**
	Produces the fixed Ansible backend projection for atomic static releases.

	All host paths and the selected release digest are required native variables.
	There is no authored command, shell, provider, credential, or inventory field.
**/
class AnsibleProjection {
	public static function build():TextArtifact {
		final bytes = Bytes.ofString([
			"---",
			"- name: Preview one immutable static release",
			"  hosts: cafops_static_site",
			"  gather_facts: false",
			"  become: true",
			"  check_mode: true",
			"  diff: true",
			"  tasks:",
			"    - name: Require exact native bindings",
			"      ansible.builtin.assert:",
			"        that:",
			"          - cafops_release_archive is defined",
			"          - cafops_release_digest is defined",
			"          - cafops_releases_root is defined",
			"          - cafops_current_link is defined",
			"          - cafops_nginx_template is defined",
			"          - cafops_nginx_site_path is defined",
			"        quiet: true",
			"",
			"    - name: Create the immutable release directory",
			"      ansible.builtin.file:",
			"        path: \"{{ cafops_releases_root }}/{{ cafops_release_digest }}\"",
			"        state: directory",
			"        owner: root",
			"        group: root",
			"        mode: \"0755\"",
			"",
			"    - name: Expand the verified release archive",
			"      ansible.builtin.unarchive:",
			"        src: \"{{ cafops_release_archive }}\"",
			"        dest: \"{{ cafops_releases_root }}/{{ cafops_release_digest }}\"",
			"        remote_src: false",
			"        owner: root",
			"        group: root",
			"",
			"    - name: Install the rendered nginx site candidate",
			"      ansible.builtin.template:",
			"        src: \"{{ cafops_nginx_template }}\"",
			"        dest: \"{{ cafops_nginx_site_path }}\"",
			"        owner: root",
			"        group: root",
			"        mode: \"0644\"",
			"",
			"    - name: Select the immutable release",
			"      ansible.builtin.file:",
			"        src: \"{{ cafops_releases_root }}/{{ cafops_release_digest }}\"",
			"        dest: \"{{ cafops_current_link }}\"",
			"        state: link",
			"        force: true",
			""
		].join("\n"));
		return {bytes: bytes, digest: digestBytes(bytes)};
	}
}
