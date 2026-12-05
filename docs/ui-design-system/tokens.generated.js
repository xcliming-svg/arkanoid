// Generated from DESIGN_TOKENS.json; do not hand edit. Draft only.
window.UI_TOKENS = {
  "schema": "arkanoid.ui.tokens/1",
  "version": "0.1.1-draft",
  "status": "candidate_not_approved",
  "units": {
    "size": "logical_px",
    "time": "ms",
    "number": "unitless",
    "color": "sRGB hex"
  },
  "source": "UI_RULES.md + index.html + target project.godot; proposed values specifically identified in UI_DECISIONS.md; comparison variants 36/48 and menu composition observed in source and prior candidate; no default change.",
  "primitive": {
    "color": {
      "world": "#151923",
      "band": "#10131B",
      "panel": "#2B2F36",
      "outline": "#16191B",
      "frameLight": "#B9B9AD",
      "frameDark": "#868A81",
      "selectedLight": "#E0C58A",
      "selectedDark": "#AD9565",
      "text": "#D7D4C9",
      "body": "#C6BAAD",
      "muted": "#AAA292",
      "coin": "#FAD246",
      "coinShadow": "#BE8C1E",
      "coinOutline": "#181420",
      "lockedEdge": "#414650",
      "danger": "#C85D5D",
      "dangerText": "#D48383",
      "focus": "#F0D375",
      "overlay": "#000000"
    },
    "size": {
      "p1": 1,
      "p2": 2,
      "p3": 3,
      "p4": 4,
      "p6": 6,
      "p8": 8,
      "p9": 9,
      "p10": 10,
      "p11": 11,
      "p12": 12,
      "p16": 16,
      "p18": 18,
      "p20": 20,
      "p26": 26,
      "p32": 32,
      "p40": 40,
      "p42": 42,
      "p100": 100,
      "p228": 228,
      "p576": 576,
      "p1024": 1024,
      "p24": 24,
      "p27": 27,
      "p36": 36,
      "p48": 48,
      "p168": 168,
      "p260": 260,
      "p300": 300
    },
    "number": {
      "hover": 1.25,
      "availableAlpha": 0.45,
      "dragAlpha": 0.4,
      "gridAlpha": 0.04,
      "buildGridAlpha": 0.35,
      "buildFillAlpha": 0.08,
      "invalidFillAlpha": 0.13,
      "modalAlpha": 0.82,
      "treeZoomDefault": 0.8,
      "treeZoomMin": 0.6,
      "treeZoomMax": 1.5,
      "treeZoomStep": 0.1
    },
    "time": {
      "pulse": 1600,
      "pulseRest": 2000,
      "feedback": 120
    },
    "font": {
      "family": "Fusion Pixel",
      "version": "2026.11.10",
      "variant8": "8px proportional",
      "variant10": "10px proportional",
      "variant12": "12px proportional"
    }
  },
  "semantic": {
    "color": {
      "surface": "{primitive.color.panel}",
      "world": "{primitive.color.world}",
      "band": "{primitive.color.band}",
      "textPrimary": "{primitive.color.text}",
      "textBody": "{primitive.color.body}",
      "textMuted": "{primitive.color.muted}",
      "resourceCoin": "{primitive.color.coin}",
      "resourceCoinShadow": "{primitive.color.coinShadow}",
      "resourceCoinOutline": "{primitive.color.coinOutline}",
      "frame": "{primitive.color.frameLight}",
      "frameSecondary": "{primitive.color.frameDark}",
      "selection": "{primitive.color.selectedLight}",
      "selectionSecondary": "{primitive.color.selectedDark}",
      "focus": "{primitive.color.focus}",
      "danger": "{primitive.color.danger}",
      "dangerText": "{primitive.color.dangerText}",
      "outline": "{primitive.color.outline}",
      "edgeLocked": "{primitive.color.lockedEdge}",
      "edgeReady": "{primitive.color.frameDark}",
      "edgeOwned": "{primitive.color.frameLight}",
      "scrim": "{primitive.color.overlay}"
    },
    "type": {
      "micro": "{primitive.size.p8}",
      "hudLabel": "{primitive.size.p9}",
      "hudValue": "{primitive.size.p10}",
      "body": "{primitive.size.p10}",
      "detailTitle": "{primitive.size.p12}",
      "sectionTitle": "{primitive.size.p16}",
      "mainTitle": "{primitive.size.p32}",
      "readableMenu": "{primitive.size.p20}"
    },
    "interaction": {
      "hoverBrightness": "{primitive.number.hover}",
      "availableOpacity": "{primitive.number.availableAlpha}",
      "dragOpacity": "{primitive.number.dragAlpha}",
      "pulseDuration": "{primitive.time.pulse}",
      "pulseRest": "{primitive.time.pulseRest}",
      "feedbackDuration": "{primitive.time.feedback}"
    }
  },
  "component": {
    "slot": {
      "size": "{primitive.size.p40}",
      "interior": "{primitive.size.p32}",
      "frame": "{primitive.size.p4}",
      "gap": "{primitive.size.p8}",
      "wallGap": "{primitive.size.p16}",
      "rankInset": "{primitive.size.p4}",
      "previewSize": "{primitive.size.p32}",
      "compareCompact": "{primitive.size.p36}",
      "compareLarge": "{primitive.size.p48}"
    },
    "button": {
      "height": "{primitive.size.p32}",
      "minWidth": "{primitive.size.p100}",
      "paddingX": "{primitive.size.p12}",
      "secondaryHeight": "{primitive.size.p26}",
      "purchaseWidth": "{component.slot.size}",
      "purchaseHeight": "{primitive.size.p18}",
      "purchaseGap": "{primitive.size.p3}",
      "menuHeight": "{primitive.size.p42}",
      "closeHit": "{primitive.size.p18}"
    },
    "detail": {
      "width": "{primitive.size.p228}",
      "padding": "{primitive.size.p12}",
      "sectionGap": "{primitive.size.p10}",
      "headerGap": "{primitive.size.p8}",
      "requirementBox": "{primitive.size.p11}",
      "previewSize": "{component.slot.previewSize}"
    },
    "icon": {
      "hudCell": "{primitive.size.p9}",
      "coinSmall": "{primitive.size.p9}",
      "coinLarge": "{primitive.size.p18}",
      "close": "{primitive.size.p8}"
    },
    "hp": {
      "height": "{primitive.size.p6}",
      "border": "{primitive.size.p1}"
    },
    "tree": {
      "edgeWidth": "{primitive.size.p2}",
      "grid": "{primitive.size.p32}",
      "gridOpacity": "{primitive.number.gridAlpha}",
      "zoomDefault": "{primitive.number.treeZoomDefault}",
      "zoomMin": "{primitive.number.treeZoomMin}",
      "zoomMax": "{primitive.number.treeZoomMax}",
      "zoomStep": "{primitive.number.treeZoomStep}"
    },
    "build": {
      "gridOpacity": "{primitive.number.buildGridAlpha}",
      "validFill": "{primitive.number.buildFillAlpha}",
      "invalidFill": "{primitive.number.invalidFillAlpha}"
    },
    "modal": {
      "padding": "{primitive.size.p12}",
      "opacity": "{primitive.number.modalAlpha}",
      "width": "{primitive.size.p300}"
    },
    "menu": {
      "width": "{primitive.size.p260}",
      "actionWidth": "{primitive.size.p168}",
      "emblem": "{primitive.size.p48}",
      "emblemArt": "{primitive.size.p27}"
    }
  },
  "layout": {
    "viewport": {
      "width": "{primitive.size.p1024}",
      "height": "{primitive.size.p576}"
    },
    "space": {
      "micro": "{primitive.size.p2}",
      "tight": "{primitive.size.p4}",
      "normal": "{primitive.size.p8}",
      "panel": "{primitive.size.p12}",
      "group": "{primitive.size.p16}"
    },
    "tree": {
      "sidePadding": "{primitive.size.p16}"
    }
  }
};
