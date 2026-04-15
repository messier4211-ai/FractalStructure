# Fractal Structure Indicator

A market structure indicator based on a finite state machine that identifies fractal highs/lows, break of structure (BOS), and market structure shifts (MS).

## How It Works

The indicator runs a state machine with four states:

| State | Description |
|-------|-------------|
| `BULL_CONT` | Bullish continuation — each bar breaches previous bar's high |
| `BULL_PB` | Bullish pullback — waiting for weak high to be breached |
| `BEAR_CONT` | Bearish continuation — each bar breaches previous bar's low |
| `BEAR_PB` | Bearish pullback — waiting for weak low to be breached |

### Markings

- **WH / WL** — Weak High / Weak Low (gray). Formed when price fails to continue. These are tentative levels.
- **SH / SL** — Strong High / Strong Low (colored). Confirmed fractal levels. When a weak level is breached (BOS), the pullback's extreme becomes a strong level. When a strong level is breached (MS), the weak level gets promoted to strong.
- **BOS** — Break of Structure (dashed line). Weak level breach = trend continuation confirmed.
- **MS** — Market Structure shift (dashed line). Strong level breach = trend reversal.

### State Transitions

```
BULL_CONT ──[fail to breach prev high]──→ BULL_PB (mark WH)
BULL_PB   ──[breach WH]──→ BULL_CONT     (BOS + mark SL)
BULL_*    ──[breach SL]──→ BEAR_*         (MS + WH→SH promotion)
```

Bear side is the mirror image.

### Convergence Property

The state machine converges regardless of initial state (BULL or BEAR). Empirical testing on XAUUSD 1-min bars shows 100% convergence with an average of ~3 bars.

## Versions

| File | Platform |
|------|----------|
| `FractalStructure.mq5` | MetaTrader 5 |
| `FractalStructure.pine` | TradingView (Pine Script v6) |

## Installation

### MetaTrader 5
Copy `FractalStructure.mq5` to `MQL5/Indicators/` and compile with MetaEditor.

### TradingView
Open Pine Editor, paste the contents of `FractalStructure.pine`, and add to chart.

## License

MIT
