// Metro gives a picture in the application package as the default export of its file.
declare module '*.png' {
  const source: import('react-native').ImageSourcePropType;
  export default source;
}
