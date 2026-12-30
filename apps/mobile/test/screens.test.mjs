// Execute the real generated React components. The leaves are inert host names,
// so we can inspect the native props without pretending to measure a phone.
import assert from 'node:assert/strict';
import { build } from 'esbuild';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('../', import.meta.url));
await build({
  absWorkingDir: root,
  stdin: {
    contents: `
    export {PhoneScreens, Wish} from './src-gen/gamecarry/mobile/ui/PhoneScreens';
    export {PhoneFlow, Event, Notice} from './src-gen/gamecarry/mobile/flow/PhoneFlow';
  `,
    resolveDir: root,
  },
  bundle: true,
  platform: 'node',
  format: 'cjs',
  jsx: 'automatic',
  outfile: 'runtime-gen/screen-contract.cjs',
  loader: { '.png': 'dataurl' },
  plugins: [
    {
      name: 'native-leaves',
      setup(build) {
        build.onResolve({ filter: /^react-native$/ }, () => ({
          path: 'leaves',
          namespace: 'test',
        }));
        build.onLoad({ filter: /.*/, namespace: 'test' }, () => ({
          contents:
            "export const View='View', Text='Text', ScrollView='ScrollView', StatusBar='StatusBar', Image='Image', Pressable='Pressable';",
        }));
      },
    },
  ],
});
const { PhoneScreens, PhoneFlow, Wish, Event, Notice } = (
  await import('../runtime-gen/screen-contract.cjs')
).default;

function contrast(a, b) {
  function luminance(color) {
    assert.match(color, /^#[a-f0-9]{6}$/i);
    const rgb = color
      .slice(1)
      .match(/../g)
      .map((hex) => parseInt(hex, 16) / 255)
      .map((c) => (c <= 0.04045 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4));
    return 0.2126 * rgb[0] + 0.7152 * rgb[1] + 0.0722 * rgb[2];
  }
  const values = [luminance(a), luminance(b)];
  return (Math.max(...values) + 0.05) / (Math.min(...values) + 0.05);
}

function render(model, frame) {
  const statusBars = [];
  const nodes = new Map(),
    wishes = [];
  function visit(node, parent, background) {
    if (Array.isArray(node))
      return node.forEach((item) => visit(item, parent, background));
    if (!node || typeof node !== 'object') return;
    const { type, props } = node;
    if (typeof type === 'function')
      return visit(type(props), parent, background);
    const { style = {}, children, testID } = props;
    const surface = style.backgroundColor ?? background;
    if (type === 'StatusBar') statusBars.push(props.barStyle);
    if (testID) {
      assert.ok(!nodes.has(testID), testID);
      nodes.set(testID, { ...props, parent, key: node.key });
    }
    if (type === 'Pressable') {
      assert.equal(props.accessibilityRole, 'button');
      assert.ok(props.accessibilityLabel.trim());
      assert.ok(style.minHeight >= 48 && style.minWidth >= 48);
      assert.equal(props.accessibilityState.disabled, props.disabled);
    }
    if (type === 'Text' && style.color && surface) {
      assert.ok(
        contrast(style.color, surface) >= 4.5,
        `${style.color} text on ${surface}`,
      );
    }
    visit(children, props, surface);
  }
  visit(
    PhoneScreens.render({ model, frame, wish: (value) => wishes.push(value) }),
  );
  assert.deepEqual(statusBars, [frame.dark ? 'light-content' : 'dark-content']);
  return {
    get: (id) => {
      assert.ok(nodes.has(id), id);
      return nodes.get(id);
    },
    press: (id) => {
      nodes.get(id).onPress({});
      assert.equal(wishes.length, 1);
      return wishes.pop();
    },
  };
}

for (const width of [320, 800])
  for (const dark of [false, true]) {
    test(`native screens at ${width} dp, dark=${dark}`, () => {
      const frame = {
        width,
        dark,
        insets: { top: 24, bottom: 16, left: 4, right: 4 },
      };
      const initial = PhoneFlow.initial();
      const home = render(initial, frame);
      assert.equal(
        home.get('task-from-pc').parent.style.flexDirection,
        width < 720 ? 'column' : 'row',
      );
      assert.equal(home.get('home-title').accessibilityRole, 'header');
      assert.equal(home.press('choose-backup'), Wish.ChooseFile);
      assert.equal(home.press('choose-world-file'), Wish.ChooseFile);
      const scroll = home.get('screen-scroll');
      const saved = PhoneFlow.reduce(
        initial,
        Event.Noticed(Notice.Saved('Orchard.gpb')),
      );
      const result = render(saved, frame);
      assert.equal(result.get('notice').accessibilityLiveRegion, 'polite');
      assert.notEqual(result.get('screen-scroll').key, scroll.key);
      const refresh = render(
        PhoneFlow.reduce(saved, Event.FilesListed([])),
        frame,
      );
      assert.equal(
        refresh.get('screen-scroll').key,
        result.get('screen-scroll').key,
      );
      assert.ok(scroll.parent.style.paddingTop >= frame.insets.top);
      assert.ok(scroll.parent.style.paddingBottom >= frame.insets.bottom);
      const file = { name: 'Orchard.gpb', document: 'example', sizeBytes: 40 };
      const model = PhoneFlow.reduce(initial, Event.FilesListed([file]));
      const list = render(model, frame);
      const question = PhoneFlow.reduce(
        model,
        list.press('delete-stored-0').event,
      );
      const confirm = render(question, frame);
      assert.notEqual(confirm.get('screen-scroll').key, scroll.key);
      assert.deepEqual(confirm.press('delete-yes'), Wish.Delete(file));
      const kept = PhoneFlow.reduce(question, confirm.press('delete-no').event);
      assert.deepEqual(kept.files, [file]);
      const working = PhoneFlow.reduce(kept, list.press('open-stored-0').event);
      assert.equal(PhoneScreens.screenId(working), 'screen-working');
      const unavailable = PhoneFlow.reduce(kept, Event.FilesUnavailable);
      render(unavailable, frame).get('stored-files-unavailable');
    });
  }
