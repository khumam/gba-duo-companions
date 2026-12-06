// Writes layout.json for the Light Platinum "trainer console". Every ring page shares a header band (page name +
// ring dots, clock, money, dex, badge gems) and the bottom bar (prev | current | next):
//
//   node art/layout.mjs

import fs from "node:fs";

const box = (cls, children, extra = {}) => ({ type: "box", class: cls, children, ...extra });
const text = (cls, t, extra = {}) => ({ type: "text", class: cls, text: t, ...extra });
const img = (cls, src, extra = {}) => ({ type: "image", class: cls, src, ...extra });
const ui = (n) => `asset:ui/${n}.png`;
const grow = box("grow", []);
const list = (cls, items, template, extra = {}) => ({ type: "list", class: cls, items, template, ...extra });

// ---- chrome ------------------------------------------------------------------------------
const RING = [["bag", "BAG"], ["map", "MAP"], ["party", "POKéMON"], ["dex", "POKéDEX"], ["options", "OPTIONS"]];

const gems = list("gems", "$badges", img("gem", "$src", { classIf: { off: "$locked" } }));
const stat = (icon, value, cls = "") => box(`hstat ${cls}`.trim(), [img("hicon", ui(icon)), text("hval", value)]);
const header = (title, active) =>
  box("hdr", [
    box("hdr-title", [img("hdr-emblem", ui("px-emblem")),
      text("hdr-name", title),
      box("hdr-dots", RING.map((_, i) => box(`dot${i === active ? " on" : ""}`, []))),
    ]),
    box("hdr-tail", [stat("clock", "{time}"), stat("coin", "{money}", "money"), gems]),
  ]);
const detailHeader = box("hdr", [
  box("hdr-title", [img("hdr-emblem", ui("px-emblem")),text("hdr-name", "POKéMON INFO")]),
  box("hdr-tail", [stat("clock", "{time}"), stat("coin", "{money}", "money"), gems]),
]);
const battleHeader = (title) =>
  box("hdr hdr-battle", [
    box("hdr-title", [img("hdr-emblem", ui("px-emblem")),text("hdr-name", title)]),
    box("hdr-tail", [text("hdr-where", "{map.route}"), grow, stat("coin", "{money}", "money")]),
  ]);

const nav = (to, label, side) => ({
  type: "button",
  class: `bar-btn bar-${side}`,
  onClick: [{ navigate: to }],
  children: [
    ...(side === "l" ? [img("chev", ui("chev-l"))] : []),
    text("bar-label", label),
    ...(side === "r" ? [img("chev", ui("chev-r"))] : []),
  ],
});
const ringBar = (i, mid) => {
  const [pp, pl] = RING[(i + RING.length - 1) % RING.length];
  const [np, nl] = RING[(i + 1) % RING.length];
  return box("bar", [nav(pp, pl, "l"), box("bar-mid", [text("bar-title", mid ?? RING[i][1])]), nav(np, nl, "r")]);
};
const backBtn = (side, label = "BACK") => ({
  type: "button",
  class: `bar-btn bar-${side}`,
  onClick: "back",
  children: [text("bar-label", label)],
});

// ---- shared pieces ------------------------------------------------------------------------
const win = (cls, title, body, chip) =>
  box(`win ${cls}`, [
    box("wtop", [box("wtab", [text("wtab-text", title)]), grow, ...(chip ? [chip] : [])]),
    box("wbody", body),
  ]);
const chip = (t, cls = "") => box(`chip ${cls}`.trim(), [text("chip-text", t)]);

const hp = (p) =>
  box("hp-row", [
    box("hp-tag", [text("hp-tag-text", "HP")]),
    {
      type: "bar",
      class: "hp",
      classIf: { high: `$${p}hpHigh`, mid: `$${p}hpMid`, low: `$${p}hpLow` },
      value: `$${p}hpPct`,
      max: 1,
    },
  ]);
const sprite = (p, cls) => box(`sprite-slot ${cls}`, [img("sprite", `$${p}sprite`)]);
const typeRow = (p) => list("type-row", `$${p}types`, img("type-img", "$src"));
const gender = (p) => [
  img("gender", ui("male"), { visibleIf: `$${p}male` }),
  img("gender", ui("female"), { visibleIf: `$${p}female` }),
];
const status = (p) => box("status", [text("status-text", `{${p}status}`)], { visibleIf: `$${p}hasStatus` });
const page = (name, content, bar, head) => ({ name, child: box(`page page-${name}`, [head, content, bar]) });

// ---- 1. bag -------------------------------------------------------------------------------
const row = (k, v) => box("irow", [text("ikey", k), grow, text("ival", v)]);
const selectItem = [{ set: { selName: "{name}", selDesc: "{desc}", selIcon: "{icon}", selHasIcon: "{hasIcon}", selQty: "{count}", selPrice: "{price}" } }];
// A search box with a clear button; what is typed lands in ui.<state> (main.lua reads it).
const searchRow = (state, placeholder) =>
  box("search-row", [
    { type: "input", class: "search-input", state, placeholder, maxLength: 14 },
    { type: "button", class: "search-clear", onClick: { set: { [state]: "" } }, visibleIf: `$ui.${state}`, children: [text("search-clear-x", "X")] },
  ]);
const pocket = (title, path) => ({
  title,
  child: list(
    "item-list",
    `$bag.${path}`,
    box("item-row", [
      box("item-ico", [img("item-img", "$icon", { visibleIf: "$hasIcon" })]),
      text("item-name", "{name}"),
      grow,
      text("item-count", "{count}"),
    ], { onClick: selectItem }),
    { empty: "NOTHING HERE" },
  ),
});
const bagPage = box("bag-grid", [
  win("list-win", "POCKETS", [
    {
      type: "tabs",
      class: "pockets",
      tabs: [pocket("ITEMS", "items"), pocket("BALLS", "balls"), pocket("TM/HM", "tmHm"), pocket("BERRIES", "berries"), pocket("KEY", "keyItems")],
    },
  ], chip("{bag.total} ITEMS", "chip-lilac")),
  win("insp-win", "ITEM", [
    box("insp-empty", [text("insp-empty-text", "YOUR BAG IS EMPTY"), text("insp-empty-sub", "ITEMS SHOW UP HERE AS YOU FIND THEM")], { visibleIf: "$bag.isEmpty" }),
    box("insp-head", [
      box("insp-slot", [img("insp-img", "$ui.selIcon", { visibleIf: "$ui.selHasIcon" })]),
      box("insp-title", [text("insp-name", "{ui.selName}"), box("name-row", [chip("{ui.selQty}", "chip-peach"), chip("¥{ui.selPrice}", "chip-sage")])]),
    ], { visibleIf: "$bag.hasAny" }),
    box("insp-desc", [text("insp-text", "{ui.selDesc}")], { visibleIf: "$bag.hasAny" }),
    box("insp-foot", [text("slots-k", "BAG SLOTS"), grow, text("slots-v", "{bag.used}/{bag.capacity}")]),
  ]),
]);

// ---- 2. map -------------------------------------------------------------------------------
const tile = (k, v, icon) => box("mtile", [...(icon ? [img("hicon", ui(icon))] : []), box("mtile-body", [text("mtile-k", k), text("mtile-v", v)])]);
const modeBtn = (label, mode, on) => ({
  type: "button",
  class: "map-mode",
  classIf: { on },
  onClick: [{ set: { mapView: mode } }],
  children: [text("map-mode-text", label)],
});
const pinMark = (visibleIf, left, top) =>
  box("cross-anchor", [box("halo", []), img("you", ui("pin"))], { visibleIf, bindStyle: { left, top } });
// TOWN: the live map of the area around you (drawn from the game's data); WORLD: the region with your spot. The buttons
// set $ui.mapView. Beside it, the wild Pokemon of this map: tap the method tag for the next method (grass, surf, rods).
const mapPage = box("map-area", [
  win("map-win", "MAP", [
    box("map-stage", [
      box("town-pic", [img("map-img", "$map.image"), pinMark("$map.hasMe", "{map.mx}", "{map.my}")], { visibleIf: "$map.live" }),
      box("map-off", [text("map-off-text", "THE MAP DRAWS WHEN YOU ARE OUT IN THE GAME")], { visibleIf: "$map.off" }),
      box("world-pic", [img("world-img", ui("hoenn")), pinMark("$map.hasWorldMe", "{map.wx}", "{map.wy}")], { visibleIf: "$map.showWorld" }),
    ]),
    box("map-where", [img("hicon", ui("pin")), text("map-where-text", "{map.route}"), grow, text("map-where-kind", "{map.kind}")]),
  ], box("map-modes", [modeBtn("TOWN", "town", "$map.showTown"), modeBtn("WORLD", "world", "$map.showWorld")])),
  win("wild-win", "WILD HERE", [
    box("wild", [
      {
        type: "button",
        class: "wild-method",
        onClick: { call: "nextWild" },
        children: [text("wild-label", "METHOD"), text("wild-method-text", "{map.wildMethod}")],
      },
      list("wild-mons", "$map.wild", box("wild-mon", [
        img("wild-sprite", "$sprite"),
        box("wild-info", [text("wild-name", "{name}"), text("wild-level", "{level}")]),
        box("wild-chance", [text("wild-chance-text", "{chance}")]),
      ])),
    ], { visibleIf: "$map.hasWild" }),
    box("wild wild-none", [text("wild-none-text", "NO WILD POKéMON HERE")], { visibleIf: "$map.noWild" }),
  ]),
]);

// ---- 3. pokemon ---------------------------------------------------------------------------
const DETAIL_KEYS = [
  "name", "level", "dex", "sprite", "types", "hp", "maxHp", "hpPct", "hpHigh", "hpMid", "hpLow", "male", "female",
  "ot", "id", "ability", "abilityText", "nature", "metLevel", "metPlace", "toNext", "expPct", "item", "ribbon",
  "heldIcon", "hasHeld", "friendPct", "status", "hasStatus", "statRows", "exp", "friendship", "moves", "moveDesc", "contestDesc", "condition", "sheen", "sheenPct",
];
const openFrom = (p) => [{ set: Object.fromEntries(DETAIL_KEYS.map((k) => [k, `{${p}${k}}`])) }, { navigate: "detail" }];
const openDetail = [{ set: Object.fromEntries(DETAIL_KEYS.map((k) => [k, `{${k}}`])) }, { navigate: "detail" }];

const card = box(
  "pcard",
  [
    sprite("", "sprite-s"),
    box("pcard-body", [
      box("name-row", [text("mon-name", "{name}"), ...gender(""), grow, text("lv", "Lv{level}")]),
      box("name-row", [typeRow(""), grow, status("")]),
      box("hp-line", [hp(""), text("hp-num", "{hp}/{maxHp}")]),
    ]),
  ],
  { classIf: { lead: "$lead", fainted: "$fainted" }, onClick: openDetail },
);
const partyPage = box("party-area", [
  box("team", [
    img("team-ball", ui("ball")),
    box("team-text", [text("team-k", "TEAM HP"), text("team-v", "{team.hp}/{team.maxHp}")]),
    { type: "bar", class: "hp team-bar", value: "$team.hpPct", max: 1, classIf: { high: "$team.hpHigh", mid: "$team.hpMid", low: "$team.hpLow" } },
    chip("{partyCount}/6", "chip-sage"),
  ]),
  list("pgrid", "$party", card, { empty: "NO POKéMON YET" }),
]);

// ---- 3.1 detail ----------------------------------------------------------------------------
const section = (title, ...body) => box("section", [box("section-tab", [text("section-title", title)]), ...body]);
const pill = (v) => box("pill", [text("pill-text", v)]);

const infoTab = {
  title: "INFO",
  child: box("tab-body t-info", [
    section("PROFILE", row("OT/{ui.ot}", "ID No.{ui.id}"), box("irow", [text("ikey", "TYPE/"), typeRow("ui.")])),
    section("ABILITY", row("{ui.ability}", ""), text("idesc", "{ui.abilityText}")),
    section("TRAINER MEMO", text("idesc", "{ui.nature} nature, met at Lv{ui.metLevel}, {ui.metPlace}.")),
  ]),
};
const statRow = box(
  "srow",
  [
    text("stat-name", "{label}"),
    { type: "bar", class: "sbar", classIf: { up: "$up", down: "$down" }, value: "$pct", max: 1 },
    text("stat-val", "{value}"),
    text("stat-ev", "{ev}"),
  ],
  { classIf: { up: "$up", down: "$down" } },
);
const skillsTab = {
  title: "SKILLS",
  child: box("tab-body t-skills", [
    section("STATS", list("stat-list", "$ui.statRows", statRow)),
    section("EXP.", box("exp-block", [box("irow", [text("ikey", "EXP. POINTS"), grow, text("ival", "{ui.exp}")]), box("irow", [text("ikey", "NEXT LV."), grow, text("ival", "{ui.toNext}")]), { type: "bar", class: "exp", value: "$ui.expPct", max: 1 }])),
  ]),
};
const moveCard = (setKey, descKey, chipNode, sub) =>
  box("mrow", [
    chipNode,
    box("mmain", [text("mname", "{name}"), sub]),
    box("mpp", [text("mpp-num", "{pp}"), { type: "bar", class: "ppbar", value: "$ppPct", max: 1, classIf: { low: "$ppLow" } }]),
  ], { onClick: [{ set: { [setKey]: `{${descKey}}` } }], visibleIf: "$has" });
const movesTab = {
  title: "MOVES",
  child: box("tab-body t-moves", [
    section("MOVES", list("mlist", "$ui.moves", moveCard("moveDesc", "desc", box("mchip", [img("type-img", "$type", { visibleIf: "$has" })]), text("msub", "PWR {power}  ACC {acc}")))),
    section("DESCRIPTION", text("mdesc", "{ui.moveDesc}")),
  ]),
};
const condRow = box("crow", [text("cond-name", "{label}"), { type: "bar", class: "cbar", value: "$pct", max: 1, bindStyle: { "--c": "{color}" } }, text("cond-val", "{value}")]);
const contestTab = {
  title: "CONTEST",
  child: box("tab-body t-contest", [
    section("CONDITION", list("cond-list", "$ui.condition", condRow)),
    section("MOVES", list("mlist compact", "$ui.moves", moveCard("contestDesc", "cdesc", box("mchip wide", [box("cchip", [text("cchip-text", "{contest}")], { visibleIf: "$has", bindStyle: { "background-color": "{contestColor}" } })]), box("none", [])))),
  ]),
};
const detailPage = box("detail-grid", [
  box("mon-col", [
    box("mon-top", [text("dexno", "No.{ui.dex}"), grow, ...gender("ui.")]),
    box("mon-window", [sprite("ui.", "sprite-xl")]),
    text("mon-name big", "{ui.name}"),
    box("name-row", [img("ball-ico", ui("ball")), text("lv", "Lv{ui.level}"), grow, status("ui.")]),
    typeRow("ui."),
    hp("ui."),
    box("name-row", [grow, text("hp-num", "{ui.hp}/{ui.maxHp}")]),
  ]),
  { type: "tabs", class: "dtabs", tabs: [infoTab, skillsTab, movesTab, contestTab] },
]);

// ---- 4. pokedex ---------------------------------------------------------------------------
// 24 national numbers at a time (main.lua keeps the window and the selection); tap a row to read its entry.
const dexRow = box(
  "dex-row",
  [
    box("dex-thumb", [img("dex-img", "$sprite", { visibleIf: "$seen" }), text("dex-q", "?", { visibleIf: "$unseen" })]),
    box("dex-info", [text("dex-no", "No.{no}"), text("dex-name", "{name}")]),
    img("dex-ball", ui("ball"), { visibleIf: "$own" }),
  ],
  { classIf: { sel: "$sel", unseen: "$unseen" }, onClick: [{ call: "dexSelect", args: ["{num}"] }] },
);
const pager = (delta, side) => ({ type: "button", class: "pg-btn", onClick: [{ call: "dexPage", args: [delta] }], children: [img("chev", ui(`chev-${side}`))] });
const dexStat = box("dstat", [text("dstat-name", "{label}"), { type: "bar", class: "sbar", value: "$pct", max: 1 }, text("dstat-val", "{value}")]);
const dexPage = box("dex-grid", [
  win("dex-list-win", "POKéDEX", [
    searchRow("dexQuery", "NAME OR No."),
    box("pager", [pager(-1, "l"), box("pager-mid", [text("pager-text", "{dex.range}"), text("pager-sub", "PAGE {dex.page}")]), pager(1, "r")], { visibleIf: "$dex.notSearching" }),
    box("pager-found", [text("pager-found-text", "{dex.found}")], { visibleIf: "$dex.searching" }),
    list("dex-list", "$dex.entries", dexRow, { empty: "NO MATCH" }),
  ], chip("{dexCaught} OWN", "chip-peach")),
  win("dex-entry-win", "ENTRY", [
    box("dex-hero", [
      box("dex-big", [img("dex-big-img", "$dex.sel.sprite", { visibleIf: "$dex.sel.seen" }), text("dex-big-q", "?", { visibleIf: "$dex.sel.unseen" })]),
      box("dex-id", [
        box("name-row", [text("dex-sel-no", "No.{dex.sel.no}"), grow, img("dex-ball", ui("ball"), { visibleIf: "$dex.sel.own" })]),
        text("dex-sel-name", "{dex.sel.name}"),
        text("dex-cat", "{dex.sel.category}"),
        typeRow("dex.sel."),
      ]),
    ]),
    box("dex-meas", [
      box("meas", [text("meas-k", "HT"), text("meas-v", "{dex.sel.height}")]),
      box("meas", [text("meas-k", "WT"), text("meas-v", "{dex.sel.weight}")]),
      box("meas grow", [text("meas-k", "ABILITY"), text("meas-v", "{dex.sel.abilities}")]),
    ]),
    box("insp-desc", [text("insp-text", "{dex.sel.desc}")]),
    list("dex-stats", "$dex.sel.stats", dexStat),
  ], chip("{dex.sel.state}", "chip-sage")),
]);

// ---- 5. options / trainer ----------------------------------------------------------------
const idRow = (k, v, icon) => box("id-row", [box("id-ico-slot", icon ? [img("id-ico", ui(icon))] : []), text("id-key", k), grow, text("id-val", v)]);
const badge = box("badge", [img("badge-img", "$src", { classIf: { off: "$locked" } })], { classIf: { earned: "$earned", locked: "$locked" } });
const optionsPage = box("options-area", [
  win("card-win", "TRAINER CARD", [
    box("id-card", [
      box("id-band", [text("id-band-text", "IDNo."), grow, text("id-no", "{trainer.id}")]),
      box("id-rows", [
        idRow("NAME", "{trainer.name}", "ball"),
        idRow("MONEY", "{money}", "coin"),
        idRow("TIME", "{time}", "clock"),
        idRow("DEX", "{dexCaught}", "dex"),
        idRow("BADGES", "{badgeCount}/8", "id-badge"),
      ]),
    ]),
  ]),
  box("side-col", [
    win("set-win", "SETTINGS", [
      { type: "button", class: "opt-btn", onClick: { call: "wideView", args: ["toggle"] }, children: [text("opt-label", "WIDE VIEW"), grow, text("opt-state", "{_wideLabel}")] },
    ]),
    win("badge-win", "BADGES", [list("badge-grid", "$badges", badge)]),
  ]),
]);

// ---- battle --------------------------------------------------------------------------------
const combatant = (p, cls) =>
  box(`combatant ${cls}`, [
    box("c-top", [sprite(p, "sprite-m"), box("c-id", [box("name-row", [text("mon-name", `{${p}name}`), ...gender(p), grow, text("lv", `Lv{${p}level}`)]), typeRow(p), status(p)])]),
    hp(p),
    box("name-row", [chip("STATS", "chip-lilac"), grow, text("hp-num", `{${p}hp}/{${p}maxHp}`)]),
  ], { onClick: openFrom(p === "battle.you." ? "battle.youMon." : "battle.foeMon.") });
const tileBtn = (cls, label, sub, idx, on) => ({
  type: "button",
  class: `tile ${cls}`,
  classIf: { on },
  onClick: [{ call: "setAction", args: [idx] }],
  children: [text("tile-label", label), text("tile-sub", sub)],
});
// A move at a glance: type, name, how well it hits the foe, PP; the best one is outlined. Tapping one presses FIGHT in
// the game (the moves page opens by itself once the move menu is up).
const moveChip = box(
  "skill mv",
  [
    img("type-img", "$type", { visibleIf: "$has" }),
    box("skill-main", [text("skill-name", "{name}"), text("skill-sub", "PP {pp}")]),
    box("eff", [text("eff-text", "{eff}")], { classIf: { se: "$se", nve: "$nve", imm: "$imm" }, visibleIf: "$has" }),
  ],
  { classIf: { se: "$se", nve: "$nve", imm: "$imm", best: "$best" }, visibleIf: "$has", onClick: [{ call: "setAction", args: [0] }] },
);
const battlePage = box("battle-area", [
  box("combatants", [combatant("battle.you.", "c-you"), combatant("battle.foe.", "c-foe")]),
  box("moves-preview", [text("moves-title", "YOUR MOVES"), list("mvchips", "$battle.moves", moveChip)]),
  box("tiles", [
    {
      type: "button",
      class: "fight-btn",
      classIf: { on: "$battle.actFight" },
      onClick: [{ call: "setAction", args: [0] }],
      children: [text("fight-label", "FIGHT"), text("fight-sub", "{battle.bestName}")],
    },
    tileBtn("t-bag", "BAG", "{battle.bagText}", 1, "$battle.actBag"),
    tileBtn("t-mon", "POKéMON", "{partyCount} IN TEAM", 2, "$battle.actMon"),
    tileBtn("t-run", "RUN", "{battle.runText}", 3, "$battle.actRun"),
  ]),
]);

const stageRow = box("bstat", [text("stat-name", "{name}"), grow, text("stat-stage", "{stage}")], { classIf: { up: "$up", down: "$down" } });
const side = (p, cls) =>
  box(`side ${cls}`, [
    box("name-row", [text("mon-name", `{${p}name}`), ...gender(p), grow, text("lv", `Lv{${p}level}`)]),
    typeRow(p),
    hp(p),
    box("name-row", [chip("STATS", "chip-lilac"), status(p), grow, text("hp-num", `{${p}hp}/{${p}maxHp}`)]),
    list("bstat-list", `$${p}stats`, stageRow, { empty: "STATS UNCHANGED" }),
  ], { onClick: openFrom(p === "battle.you." ? "battle.youMon." : "battle.foeMon.") });
const skill = box(
  "skill",
  [
    img("type-img", "$type", { visibleIf: "$has" }),
    box("skill-main", [text("skill-name", "{name}"), text("skill-sub", "{info}")]),
    box("skill-right", [box("eff", [text("eff-text", "{eff}")], { classIf: { se: "$se", nve: "$nve", imm: "$imm" }, visibleIf: "$has" }), text("skill-pp", "{pp}")]),
  ],
  { classIf: { se: "$se", nve: "$nve", imm: "$imm", on: "$sel" }, visibleIf: "$has", onClick: [{ call: "setMove", args: ["{@index}"] }] },
);
const battleDetailPage = box("battle-area", [
  box("sides", [side("battle.you.", "side-you"), side("battle.foe.", "side-foe")]),
  list("skills", "$battle.moves", skill),
]);
const battleBar = box("bar", [{ type: "button", class: "bar-btn bar-full", onClick: [{ navigate: "battle" }], children: [text("bar-title", "BATTLE")] }]);

// ---- root ----------------------------------------------------------------------------------
const layout = box(
  "screen-root",
  [
    box("waiting", [box("boot", [img("boot-ball", ui("ball")), text("boot-title", "POKéMON"), text("boot-sub", "LIGHT PLATINUM"), text("boot-pill", "GBA Duo companion pack")])], { classIf: { gone: "$ready" } }),
    box("shell", [
      {
        type: "pages",
        initial: "bag",
        pages: [
          page("bag", bagPage, ringBar(0), header("BAG", 0)),
          page("map", mapPage, ringBar(1, "{map.route}"), header("MAP", 1)),
          page("party", partyPage, ringBar(2), header("POKéMON", 2)),
          page("detail", detailPage, box("bar", [backBtn("l"), box("bar-mid", [text("bar-title", "POKéMON INFO")]), backBtn("r")]), detailHeader),
          page("dex", dexPage, ringBar(3), header("POKéDEX", 3)),
          page("options", optionsPage, ringBar(4), header("TRAINER", 4)),
          page("battle", battlePage, battleBar, battleHeader("BATTLE")),
          page("battle-detail", battleDetailPage, battleBar, battleHeader("MOVES")),
        ],
      },
    ], { classIf: { on: "$ready" } }),
  ],
  { id: "screen" },
);


// The waiting screen's OPEN button (ui.openEarly = "1"; main.lua's update() wrapper opens the pages).
function addOpenButton(root) {
  const find = (n) => {
    if (Array.isArray(n)) { for (const v of n) { const r = find(v); if (r) return r; } return null; }
    if (n && typeof n === "object") {
      if (n.type === "box" && n.children && n.children.length && (n.visibleIf === "$waiting" || (n.classIf && n.classIf.gone === "$ready"))) return n;
      for (const v of Object.values(n)) { const r = find(v); if (r) return r; }
    }
    return null;
  };
  const holder = (n) => {
    // the box holding the first text (the card with the title), so OPEN sits with it
    for (const c of n.children || []) if (c && c.type === "text" && c.class) return n;
    for (const c of n.children || []) if (c && typeof c === "object") { const r = holder(c); if (r) return r; }
    if (n.child && typeof n.child === "object") return holder(n.child);
    return null;
  };
  let box = find(root);
  box = box && (holder(box) || box);
  if (box && !box.children.some((c) => c && c.class === "wait-open"))
    box.children.push({ type: "button", class: "wait-open", onClick: [{ set: { openEarly: "1" } }],
                        children: [{ type: "text", class: "boot-title wait-open-t", text: "OPEN" }] });
}
addOpenButton(layout);
fs.writeFileSync(new URL("../layout.json", import.meta.url), JSON.stringify(layout, null, 2) + "\n");
console.log("ok");
