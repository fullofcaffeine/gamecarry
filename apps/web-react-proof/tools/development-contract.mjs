const genesCommit = '5993901f3456b1442a66a46b89f8af0f5cdb16cd';
const helderSetVersion = '0.3.1';

export const developmentContract = Object.freeze({
  haxeVersion: '4.3.7',
  genesCommit,
  helderSetVersion,
  toolingCommit: '19c9fb7197b38b5035ef286786dec71f74fabb2c',
  typescriptVersion: '5.5.4',
  haxeLibraries: Object.freeze([
    Object.freeze({
      source: `gh://github.com/fullofcaffeine/genes-ts#${genesCommit}`,
      target: `genes-ts/0.0.0/github/${genesCommit}`,
      requiredPath: `genes-ts/0.0.0/github/${genesCommit}/src`,
    }),
    Object.freeze({
      source: `haxelib:/helder.set#${helderSetVersion}`,
      target: `helder.set/${helderSetVersion}/haxelib`,
      requiredPath: `helder.set/${helderSetVersion}/haxelib/src`,
    }),
  ]),
});
