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
			"          - cafops_release_root is defined",
			"          - cafops_current_link is defined",
			"          - cafops_nginx_template is defined",
			"          - cafops_nginx_site_path is defined",
			"        quiet: true",
			"",
			"    - name: Create the immutable release directory",
			"      ansible.builtin.file:",
			"        path: \"{{ cafops_release_root }}\"",
			"        state: directory",
			"        owner: root",
			"        group: root",
			"        mode: \"0755\"",
			"",
			"    - name: Observe the verified release archive",
			"      ansible.builtin.stat:",
			"        path: \"{{ cafops_release_archive }}\"",
			"        checksum_algorithm: sha256",
			"        get_checksum: true",
			"      register: cafops_release_archive_observation",
			"",
			"    - name: Require the exact release archive bytes",
			"      ansible.builtin.assert:",
			"        that:",
			"          - cafops_release_archive_observation.stat.isreg",
			"          - cafops_release_archive_observation.stat.checksum == (cafops_release_digest | regex_replace('^sha256:', ''))",
			"        quiet: true",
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
			"        src: \"{{ cafops_release_root }}\"",
			"        dest: \"{{ cafops_current_link }}\"",
			"        state: link",
			"        force: true",
			""
		].join("\n"));
		return {bytes: bytes, digest: digestBytes(bytes)};
	}
}
