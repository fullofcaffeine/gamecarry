package gamecarry.landing;

import genes.react.Element;
import genes.react.JSX.*;

/**
	Public, no-account download status page.

	No release link appears until a later release pipeline supplies independently
	verified artifact metadata. This page therefore tells the truth today without
	needing JavaScript, an account, or filesystem authority.
**/
@:jsx_inline_markup
class DownloadPage {
	@:genes.reactComponent
	public static function Component():Element {
		return <div className="landing-frame min-h-screen">
			<a className="skip-link" href="#download-content">Skip to download status</a>

			<header className="site-header">
				<a className="landing-brand" href="/" aria-label="GameCarry home">
					<span className="landing-mark" aria-hidden="true">GC</span>
					<span>GameCarry</span>
				</a>
				<nav aria-label="Public navigation">
					<a href="/#how-it-works">How it works</a>
					<a href="/#proof">What gets proven</a>
					<a className="header-action" href="/download" aria-current="page">Download</a>
				</nav>
			</header>

			<main id="download-content">
				<section className="mx-auto grid w-[min(1240px,calc(100%_-_48px))] grid-cols-[1.08fr_0.92fr] items-center gap-20 py-28 max-[860px]:w-[min(680px,calc(100%_-_32px))] max-[860px]:grid-cols-1 max-[860px]:gap-14 max-[520px]:py-16" aria-labelledby="download-title">
					<div>
						<p className="mb-6 text-[11px] font-extrabold uppercase tracking-[0.15em] text-[var(--green-deep)]">Release desk · public status</p>
						<h1 id="download-title" className="m-0 max-w-[760px] font-serif text-[clamp(54px,7vw,98px)] font-medium leading-[0.91] tracking-[-0.055em]">Downloads that arrive with <em className="text-[var(--green-deep)]">their receipts.</em></h1>
						<p className="mt-9 max-w-[650px] text-[clamp(18px,2vw,22px)] leading-[1.6] text-[#444941]">GameCarry is still in early development. Public installers are not available yet—and this page will not turn a planned build into a pretend download.</p>
						<div className="mt-9 flex flex-wrap items-center gap-6">
							<a className="primary-action" href="/">Explore how archives work <span aria-hidden="true">→</span></a>
							<span className="font-mono text-[11px] uppercase tracking-[0.1em] text-[var(--ink-muted)]">No account · no waitlist gate</span>
						</div>
					</div>

					<aside className="rotate-[1deg] border border-[var(--line-strong)] bg-[var(--paper)] p-5 shadow-[16px_18px_0_var(--paper-deep)] max-[860px]:w-full" aria-label="Current release status">
						<div className="flex items-center justify-between border-b border-[var(--line-strong)] pb-4 font-mono text-[10px] tracking-[0.08em]">
							<span>RELEASE / PUBLIC</span>
							<strong className="text-[var(--amber)]">Not published</strong>
						</div>
						<div className="my-10 grid place-items-center">
							<div className="grid size-40 place-items-center rounded-full border border-[var(--ink)] text-center">
								<span className="font-serif text-5xl leading-none">GC</span>
								<small className="-mt-10 text-[8px] font-extrabold tracking-[0.2em]">RELEASE DESK</small>
							</div>
						</div>
						<dl className="m-0 border-t border-[var(--line-strong)] text-xs">
							<div className="grid grid-cols-[110px_1fr] border-b border-[var(--line)] py-3"><dt className="text-[var(--ink-muted)]">Current state</dt><dd className="m-0 font-bold">Pre-release development</dd></div>
							<div className="grid grid-cols-[110px_1fr] border-b border-[var(--line)] py-3"><dt className="text-[var(--ink-muted)]">Public files</dt><dd className="m-0 font-bold">None verified</dd></div>
							<div className="grid grid-cols-[110px_1fr] py-3"><dt className="text-[var(--ink-muted)]">Next proof</dt><dd className="m-0 font-bold">Verified release metadata</dd></div>
						</dl>
					</aside>
				</section>

				<section className="border-y border-[#545850] bg-[var(--graphite-deep)] text-[var(--paper)]" aria-labelledby="surface-title">
					<div className="mx-auto w-[min(1240px,calc(100%_-_48px))] py-24 max-[860px]:w-[min(680px,calc(100%_-_32px))]">
						<div className="grid grid-cols-[0.8fr_1.2fr] gap-16 max-[860px]:grid-cols-1 max-[860px]:gap-6">
							<p className="m-0 text-[11px] font-extrabold uppercase tracking-[0.15em] text-[#8bc79d]">Planned surfaces</p>
							<h2 id="surface-title" className="m-0 font-serif text-[clamp(42px,5vw,68px)] font-medium leading-[0.98] tracking-[-0.045em]">One archive contract.<br/>Different jobs.</h2>
						</div>

						<div className="mt-16 grid grid-cols-3 border border-[#4a4e47] max-[860px]:grid-cols-1">
							<article className="min-h-72 border-r border-[#4a4e47] p-7 max-[860px]:border-r-0 max-[860px]:border-b">
								<div className="flex justify-between font-mono text-[10px] tracking-[0.1em] text-[#8f968b]"><span>01 / DESKTOP</span><strong className="text-[#d7a16f]">PLANNED</strong></div>
								<h3 className="mt-20 font-serif text-3xl">Full archive workspace</h3>
								<p className="mt-3 text-sm leading-6 text-[#b9beb5]">Create, verify, restore, and move complete archives on the machine that can actually read the game files.</p>
							</article>
							<article className="min-h-72 border-r border-[#4a4e47] p-7 max-[860px]:border-r-0 max-[860px]:border-b">
								<div className="flex justify-between font-mono text-[10px] tracking-[0.1em] text-[#8f968b]"><span>02 / CLI</span><strong className="text-[#d7a16f]">PLANNED</strong></div>
								<h3 className="mt-20 font-serif text-3xl">Scriptable proof</h3>
								<p className="mt-3 text-sm leading-6 text-[#b9beb5]">Inspect archive facts and automation receipts without replacing them with a vague green checkmark.</p>
							</article>
							<article className="min-h-72 p-7">
								<div className="flex justify-between font-mono text-[10px] tracking-[0.1em] text-[#8f968b]"><span>03 / MOBILE</span><strong className="text-[#8bc79d]">LATER</strong></div>
								<h3 className="mt-20 font-serif text-3xl">Handoff companion</h3>
								<p className="mt-3 text-sm leading-6 text-[#b9beb5]">Receive, inspect, and confirm a transfer on the device you carry—without pretending it can browse another device's private files.</p>
							</article>
						</div>
					</div>
				</section>

				<section className="mx-auto grid w-[min(1240px,calc(100%_-_48px))] grid-cols-[0.9fr_1.1fr] gap-20 py-28 max-[860px]:w-[min(680px,calc(100%_-_32px))] max-[860px]:grid-cols-1 max-[520px]:py-20" aria-labelledby="evidence-title">
					<div>
						<p className="mb-6 text-[11px] font-extrabold uppercase tracking-[0.15em] text-[var(--green-deep)]">Before a button appears</p>
						<h2 id="evidence-title" className="m-0 font-serif text-[clamp(42px,5vw,66px)] font-medium leading-[0.98] tracking-[-0.045em]">The file has to identify itself.</h2>
					</div>
					<ol className="m-0 grid list-none gap-px bg-[var(--line-strong)] p-px">
						<li className="grid grid-cols-[48px_1fr] gap-5 bg-[var(--paper)] p-6"><span className="font-mono text-[10px] text-[var(--green-deep)]">01</span><div><strong>Exact platform and version</strong><p className="mt-2 text-sm leading-6 text-[var(--ink-muted)]">The label must match the bytes, not a floating “latest” promise.</p></div></li>
						<li className="grid grid-cols-[48px_1fr] gap-5 bg-[var(--paper)] p-6"><span className="font-mono text-[10px] text-[var(--green-deep)]">02</span><div><strong>Size and SHA-256 digest</strong><p className="mt-2 text-sm leading-6 text-[var(--ink-muted)]">The final download is checked against immutable release metadata.</p></div></li>
						<li className="grid grid-cols-[48px_1fr] gap-5 bg-[var(--paper)] p-6"><span className="font-mono text-[10px] text-[var(--green-deep)]">03</span><div><strong>Availability proved separately</strong><p className="mt-2 text-sm leading-6 text-[var(--ink-muted)]">A planned asset never becomes public just because a page was generated.</p></div></li>
					</ol>
				</section>
			</main>

			<footer className="site-footer">
				<div><span className="landing-mark" aria-hidden="true">GC</span><strong>GameCarry</strong></div>
				<p>Local-first, verifiable game backup and portability.</p>
				<a href="/">Return home ↑</a>
			</footer>
		</div>;
	}
}
