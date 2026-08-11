import { StyleSheet, Text, View } from 'react-native';

/**
 * Temporary host smoke screen.
 *
 * GC-MOB.2 replaces this product UI with Haxe-authored React Native output.
 * This file only proves that the Expo development client can load the app.
 */
export default function App() {
  return (
    <View style={styles.screen}>
      <Text accessibilityRole="header" style={styles.title}>
        GameCarry mobile handoff
      </Text>
      <Text style={styles.body}>
        Open and verify a desktop-created backup on this device.
      </Text>
    </View>
  );
}

const styles = StyleSheet.create({
  body: {
    color: '#a9b4c2',
    fontSize: 17,
    lineHeight: 25,
    textAlign: 'center',
  },
  screen: {
    alignItems: 'center',
    backgroundColor: '#0b1118',
    flex: 1,
    gap: 16,
    justifyContent: 'center',
    padding: 32,
  },
  title: {
    color: '#f7f9fb',
    fontSize: 28,
    fontWeight: '700',
    textAlign: 'center',
  },
});
