package gamecarry.desktop.renderer.game;

import gamecarry.desktop.renderer.library.Cover;
import genes.react.Element;
import genes.react.JSX.*;
import uihx.dom.Button;
import uihx.dom.Icon;
import uihx.dom.StatusChip;

typedef GamePlaceProps = {
  final onBack:()->Void;
  final onCheck:()->Void;
}

/**
 * The page of Minecraft Bedrock: what GameCarry can do with it in this app.
 *
 * Each line names one function and its true state. Only a function that works
 * has a button. The page shows no backup, date, or size, because the app does
 * not look at an installed game yet.
 */
@:genes.reactComponent
function GamePlace(props:GamePlaceProps):Element
  return <section className="place place-game" aria-labelledby="place-title">
    <div className="place-back"><Button label="Library" look={Quiet} icon={Back} onClick={props.onBack} /></div>
    <div className="game-hero">
      <Cover art={MinecraftBedrock} />
      <div>
        <h1 id="place-title" tabIndex={-1}>Minecraft Bedrock</h1>
        <p className="game-facts">
          <StatusChip tone={Neutral} label="Plugin built in" />
          <StatusChip tone={Neutral} label="Rules for Windows" />
        </p>
      </div>
    </div>
    <div className="game-columns">
      <section className="panel" aria-labelledby="today-title">
        <h2 id="today-title">What GameCarry can do today</h2>
        <ul className="abilities">
          <li>
            <div><strong>Check a backup file</strong>
              <p>Read a .gpb backup again, byte by byte, and compare every file with its list.</p>
              <Button label="Check a backup file" onClick={props.onCheck} /></div>
            <StatusChip tone={Success} label="Works in this app" />
          </li>
          <li>
            <div><strong>Find worlds on this PC</strong>
              <p>The plugin describes where the game keeps worlds and packs. The app does not look for them yet.</p></div>
            <StatusChip tone={Neutral} label="Not in this app" />
          </li>
          <li>
            <div><strong>Back up a world</strong>
              <p>Being built first for the command-line tool on Windows.</p></div>
            <StatusChip tone={Neutral} label="Not built yet" />
          </li>
          <li>
            <div><strong>Restore a world</strong>
              <p>It will be called complete only after a test on a real installation succeeds.</p></div>
            <StatusChip tone={Neutral} label="Not built yet" />
          </li>
        </ul>
      </section>
      <section className="panel" aria-labelledby="plugin-title">
        <h2 id="plugin-title">About the plugin</h2>
        <dl className="facts">
          <div><dt>Game</dt><dd>Minecraft: Bedrock Edition</dd></div>
          <div><dt>Platform</dt><dd>Windows</dd></div>
          <div><dt>Knows</dt><dd>Where the game keeps its data, and which files are worlds, packs, or data that must not be copied.</dd></div>
          <div><dt>Kind</dt><dd>A description of the game, and reviewed code that ships inside GameCarry.</dd></div>
          <div><dt>Tested with</dt><dd>Made-up data, not a real game.</dd></div>
        </dl>
      </section>
    </div>
  </section>;
