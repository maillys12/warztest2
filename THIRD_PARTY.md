# Third-party source — release 3.5.0

The shared Universal foundation is maintained in this repository. The following publicly accessible 2026 sources were adapted at the user's request, retaining their original attribution. Public availability does not establish a license; no explicit license grant was found in the reviewed repositories. This notice does not relicense upstream code or assert redistribution permission.

| Component | Upstream and fixed revision | Files adapted |
|---|---|---|
| Blox Fruits | [Sankeurr/OpenSource-Blox-Fruits-Script](https://github.com/Sankeurr/OpenSource-Blox-Fruits-Script/tree/aa075462846d2bcab7ecfae86b0988fa25fe0a91), 2026-10-02 | src/core, teleport, combat, farm, player, fruits, shop, events, extras, info, main |
| Fisch | [kyle12314124/fischs](https://github.com/kyle12314124/fischs/tree/d65cc0f0a55b2ce8b3e5c9a86d31978742f4a638), 2026-11-25 | fisch.lua gameplay logic |
| 99 Nights / FONDI HUB | [p1shenak/99nightscript](https://github.com/p1shenak/99nightscript/tree/d8fc98bc0f0f60bcb3e68ce934734c3485527947), 2026-09-13 | script.lua item detection, ESP, bring and inventory logic |

## Adaptation

Original standalone UIs were replaced by scoped, Thai hub controls. Blox Fruits uses its original module interfaces behind the new UI adapter; safe initial state replaces automatic config restoration. Movement and player ESP are provided by the shared foundation. Existing game-specific systems remain available by their map tabs; original scripts are not claimed as our own work.

Fisch GUI/keybindings were replaced with hub controls, tracked worker cancellation, input availability checking and a single cleanup path. Catch counts represent minigame rounds observed by the original algorithm, not server-confirmed inventory gains.

FONDI's perpetual worker/events now have a scoped lifetime. Search results use reusable slots. Bring notifications report local attempts and do not claim server acceptance.

Blox Fruits hit capture is lazy and shared across reloads, avoiding stacked hooks; closing an active module disables its capture sink. One shared hook may remain inert until the Roblox session ends. Load config can reactivate previously saved choices.

## Official game artwork

Covers are resolved through Roblox game thumbnail URIs for Universe IDs 994732206 (Blox Fruits), 5750914919 (Fisch), and 7326934954 (99 Nights in the Forest). Artwork remains owned by its respective creators; it is not locally redrawn or claimed as original.

## Verification limits

Syntax and mocked lifecycle/control tests passed. The upstream authors' functionality claims are not independently verified in a live Roblox game. No iPad/executor session was available. Source dates alone are not compatibility evidence.
