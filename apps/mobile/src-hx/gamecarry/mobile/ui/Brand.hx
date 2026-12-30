package gamecarry.mobile.ui;

import gamecarry.mobile.native.Native.Picture;
import gamecarry.mobile.native.Native.PictureSource;
import genes.react.Element;
import genes.react.JSX.*;

/**
 * The pictures of the mark. `assets/render-icons.sh` renders them from
 * `assets/brand`. The paths start at the generated file, which is four folders
 * below the application.
 */
private extern class Pictures {
  @:jsRequire("../../../../assets/mark-light.png", "default")
  static final onLight:PictureSource;

  @:jsRequire("../../../../assets/mark-dark.png", "default")
  static final onDark:PictureSource;
}

typedef BrandMarkProps = {
  final dark:Bool;
  final size:Float;
}

/** The GameCarry mark. The name beside it carries the meaning, so a screen reader does not say the picture. */
@:genes.reactComponent
function BrandMark(props:BrandMarkProps):Element
  return <Picture accessible={false} source={props.dark ? Pictures.onDark : Pictures.onLight} style={{width: props.size, height: props.size}}
    testID="brand-mark" />;
