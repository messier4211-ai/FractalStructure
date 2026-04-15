//+------------------------------------------------------------------+
//| FractalStructure.mq5 - Fractal Level Structure State Machine     |
//|                                                                  |
//| Marks: WH/WL (weak high/low), SH/SL (strong high/low)           |
//| Lines: BOS (weak breach), MS (strong breach)                     |
//| Color line: bull=blue, bear=red                                  |
//+------------------------------------------------------------------+
#property copyright "Fractal Structure"
#property indicator_chart_window
#property indicator_buffers 2
#property indicator_plots   1
#property indicator_type1   DRAW_COLOR_LINE
#property indicator_color1  clrDodgerBlue,clrOrangeRed
#property indicator_width1  2
#property indicator_label1  "State"

//--- inputs
input color InpBullColor = clrDodgerBlue;  // Bull color
input color InpBearColor = clrOrangeRed;   // Bear color
input color InpWeakColor = clrGray;        // Weak level color
input int   InpFontSize  = 8;              // Font size

//--- buffers
double g_buf[];
double g_clr[];

//--- state enum
enum STATE { BULL_CONT, BULL_PB, BEAR_CONT, BEAR_PB };

//--- state machine vars
STATE  g_state;
double g_fl, g_fh;          // fractal low / high (strong)
int    g_fl_bar, g_fh_bar;  // their bar indices
double g_wh, g_wl;          // weak high / low
int    g_wh_bar, g_wl_bar;
double g_leg_lo, g_leg_hi;
int    g_leg_lo_bar, g_leg_hi_bar;
double g_cand_lo, g_cand_hi;
int    g_cand_lo_bar, g_cand_hi_bar;
double g_prev_h, g_prev_l;
int    g_cnt;               // unique object counter

//+------------------------------------------------------------------+
int OnInit()
{
   SetIndexBuffer(0, g_buf, INDICATOR_DATA);
   SetIndexBuffer(1, g_clr, INDICATOR_COLOR_INDEX);
   ArraySetAsSeries(g_buf, true);
   ArraySetAsSeries(g_clr, true);
   IndicatorSetString(INDICATOR_SHORTNAME, "FractalStructure");
   g_cnt = 0;
   return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
void OnDeinit(const int reason) { ObjectsDeleteAll(0, "FS_"); }

//+------------------------------------------------------------------+
bool IsBull() { return g_state == BULL_CONT || g_state == BULL_PB; }

//+------------------------------------------------------------------+
//| Drawing helpers                                                   |
//+------------------------------------------------------------------+
void Line(int bar_a, int bar_b, double price, string label, color clr)
{
   string id = IntegerToString(g_cnt++);
   string ln = "FS_ln" + id;
   string tx = "FS_tx" + id;

   datetime t1 = iTime(NULL, 0, bar_a);
   datetime t2 = iTime(NULL, 0, bar_b);

   ObjectCreate(0, ln, OBJ_TREND, 0, t1, price, t2, price);
   ObjectSetInteger(0, ln, OBJPROP_COLOR,     clr);
   ObjectSetInteger(0, ln, OBJPROP_WIDTH,     1);
   ObjectSetInteger(0, ln, OBJPROP_RAY_RIGHT, false);
   ObjectSetInteger(0, ln, OBJPROP_RAY_LEFT,  false);
   ObjectSetInteger(0, ln, OBJPROP_BACK,      true);
   ObjectSetInteger(0, ln, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, ln, OBJPROP_STYLE,     STYLE_DASH);

   int mid = (bar_a + bar_b) / 2;
   ObjectCreate(0, tx, OBJ_TEXT, 0, iTime(NULL, 0, mid), price);
   ObjectSetString(0, tx, OBJPROP_TEXT,  label);
   ObjectSetInteger(0, tx, OBJPROP_COLOR, clr);
   ObjectSetInteger(0, tx, OBJPROP_FONTSIZE, InpFontSize);
   ObjectSetString(0, tx, OBJPROP_FONT, "Arial Bold");
   ObjectSetInteger(0, tx, OBJPROP_ANCHOR, ANCHOR_LOWER);
   ObjectSetInteger(0, tx, OBJPROP_SELECTABLE, false);
}

//+------------------------------------------------------------------+
void Mark(int bar, double price, string label, color clr, bool above)
{
   string id = IntegerToString(g_cnt++);
   string nm = "FS_mk" + id;

   double pts = SymbolInfoDouble(NULL, SYMBOL_POINT);
   double off = above ? price + pts * 50 : price - pts * 50;

   ObjectCreate(0, nm, OBJ_TEXT, 0, iTime(NULL, 0, bar), off);
   ObjectSetString(0, nm, OBJPROP_TEXT,  label);
   ObjectSetInteger(0, nm, OBJPROP_COLOR, clr);
   ObjectSetInteger(0, nm, OBJPROP_FONTSIZE, InpFontSize - 1);
   ObjectSetString(0, nm, OBJPROP_FONT, "Arial");
   ObjectSetInteger(0, nm, OBJPROP_ANCHOR, above ? ANCHOR_LOWER : ANCHOR_UPPER);
   ObjectSetInteger(0, nm, OBJPROP_SELECTABLE, false);
}

//+------------------------------------------------------------------+
//| State machine core                                                |
//+------------------------------------------------------------------+
void FlipToBear(int i, double H, double L)
{
   // save old fractal low before overwriting
   double old_fl = g_fl;
   int    old_fl_bar = g_fl_bar;

   // weak high → strong high
   if(g_state == BULL_PB && g_wh > 0)
   {
      g_fh = g_wh;
      g_fh_bar = g_wh_bar;
   }
   else
   {
      if(H >= g_prev_h) { g_fh = H; g_fh_bar = i; }
      else              { g_fh = g_prev_h; g_fh_bar = i + 1; }
   }
   Mark(g_fh_bar, g_fh, "SH", InpBearColor, true);

   // MS line on the breached fractal low
   if(old_fl > 0)
   {
      Line(i, old_fl_bar, old_fl, "MS", InpBearColor);
      Mark(old_fl_bar, old_fl, "SL", InpBullColor, false);
   }

   g_fl = 0; g_fl_bar = 0;

   // enter bear sub-state
   if(L < g_prev_l)
      g_state = BEAR_CONT;
   else
   {
      g_state = BEAR_PB;
      g_wl = g_prev_l; g_wl_bar = i + 1;
      g_leg_hi = H; g_leg_hi_bar = i;
      g_cand_hi = H; g_cand_hi_bar = i;
      Mark(g_wl_bar, g_wl, "WL", InpWeakColor, false);
   }

   g_wh = 0; g_wh_bar = 0;
   g_leg_lo = 0; g_leg_lo_bar = 0;
   g_cand_lo = 0; g_cand_lo_bar = 0;
}

//+------------------------------------------------------------------+
void FlipToBull(int i, double H, double L)
{
   double old_fh = g_fh;
   int    old_fh_bar = g_fh_bar;

   // weak low → strong low
   if(g_state == BEAR_PB && g_wl > 0)
   {
      g_fl = g_wl;
      g_fl_bar = g_wl_bar;
   }
   else
   {
      if(L <= g_prev_l) { g_fl = L; g_fl_bar = i; }
      else              { g_fl = g_prev_l; g_fl_bar = i + 1; }
   }
   Mark(g_fl_bar, g_fl, "SL", InpBullColor, false);

   if(old_fh > 0)
   {
      Line(i, old_fh_bar, old_fh, "MS", InpBullColor);
      Mark(old_fh_bar, old_fh, "SH", InpBearColor, true);
   }

   g_fh = 0; g_fh_bar = 0;

   if(H > g_prev_h)
      g_state = BULL_CONT;
   else
   {
      g_state = BULL_PB;
      g_wh = g_prev_h; g_wh_bar = i + 1;
      g_leg_lo = L; g_leg_lo_bar = i;
      g_cand_lo = L; g_cand_lo_bar = i;
      Mark(g_wh_bar, g_wh, "WH", InpWeakColor, true);
   }

   g_wl = 0; g_wl_bar = 0;
   g_leg_hi = 0; g_leg_hi_bar = 0;
   g_cand_hi = 0; g_cand_hi_bar = 0;
}

//+------------------------------------------------------------------+
// MS colors are set directly in FlipToBear/FlipToBull

//+------------------------------------------------------------------+
void DoBullCont(int i, double H, double L)
{
   if(g_fl > 0 && L < g_fl) { FlipToBear(i, H, L); return; }
   if(H > g_prev_h) return;

   // enter pullback
   g_wh = g_prev_h; g_wh_bar = i + 1;
   g_leg_lo = L; g_leg_lo_bar = i;
   g_cand_lo = L; g_cand_lo_bar = i;
   g_state = BULL_PB;
   Mark(g_wh_bar, g_wh, "WH", InpWeakColor, true);
}

//+------------------------------------------------------------------+
void DoBullPB(int i, double H, double L)
{
   if(g_fl > 0 && L < g_fl) { FlipToBear(i, H, L); return; }

   // weak high breach → BOS
   if(H > g_wh)
   {
      // include breach bar
      if(L < g_leg_lo) { g_leg_lo = L; g_leg_lo_bar = i; }
      g_cand_lo = g_leg_lo; g_cand_lo_bar = g_leg_lo_bar;

      // set new fractal low
      g_fl = g_cand_lo; g_fl_bar = g_cand_lo_bar;
      Mark(g_fl_bar, g_fl, "SL", InpBullColor, false);

      // BOS line on the weak high
      Line(i, g_wh_bar, g_wh, "BOS", InpBullColor);

      g_state = BULL_CONT;
      g_wh = 0; g_wh_bar = 0;
      g_leg_lo = 0; g_leg_lo_bar = 0;
      g_cand_lo = 0; g_cand_lo_bar = 0;
      return;
   }

   // bounce (breach prev high but not weak high)
   if(H > g_prev_h)
   {
      g_cand_lo = g_leg_lo; g_cand_lo_bar = g_leg_lo_bar;
      g_leg_lo = L; g_leg_lo_bar = i;
      return;
   }

   // still pulling back
   if(L < g_leg_lo) { g_leg_lo = L; g_leg_lo_bar = i; }
}

//+------------------------------------------------------------------+
void DoBearCont(int i, double H, double L)
{
   if(g_fh > 0 && H > g_fh) { FlipToBull(i, H, L); return; }
   if(L < g_prev_l) return;

   g_wl = g_prev_l; g_wl_bar = i + 1;
   g_leg_hi = H; g_leg_hi_bar = i;
   g_cand_hi = H; g_cand_hi_bar = i;
   g_state = BEAR_PB;
   Mark(g_wl_bar, g_wl, "WL", InpWeakColor, false);
}

//+------------------------------------------------------------------+
void DoBearPB(int i, double H, double L)
{
   if(g_fh > 0 && H > g_fh) { FlipToBull(i, H, L); return; }

   // weak low breach → BOS
   if(L < g_wl)
   {
      if(H > g_leg_hi) { g_leg_hi = H; g_leg_hi_bar = i; }
      g_cand_hi = g_leg_hi; g_cand_hi_bar = g_leg_hi_bar;

      g_fh = g_cand_hi; g_fh_bar = g_cand_hi_bar;
      Mark(g_fh_bar, g_fh, "SH", InpBearColor, true);

      Line(i, g_wl_bar, g_wl, "BOS", InpBearColor);

      g_state = BEAR_CONT;
      g_wl = 0; g_wl_bar = 0;
      g_leg_hi = 0; g_leg_hi_bar = 0;
      g_cand_hi = 0; g_cand_hi_bar = 0;
      return;
   }

   // bounce
   if(L < g_prev_l)
   {
      g_cand_hi = g_leg_hi; g_cand_hi_bar = g_leg_hi_bar;
      g_leg_hi = H; g_leg_hi_bar = i;
      return;
   }

   if(H > g_leg_hi) { g_leg_hi = H; g_leg_hi_bar = i; }
}

//+------------------------------------------------------------------+
void ProcessBar(int i, double H, double L)
{
   switch(g_state)
   {
      case BULL_CONT: DoBullCont(i, H, L); break;
      case BULL_PB:   DoBullPB(i, H, L);   break;
      case BEAR_CONT: DoBearCont(i, H, L); break;
      case BEAR_PB:   DoBearPB(i, H, L);   break;
   }
}

//+------------------------------------------------------------------+
void ResetAll()
{
   g_fl = 0; g_fh = 0; g_fl_bar = 0; g_fh_bar = 0;
   g_wh = 0; g_wl = 0; g_wh_bar = 0; g_wl_bar = 0;
   g_leg_lo = 0; g_leg_hi = 0; g_leg_lo_bar = 0; g_leg_hi_bar = 0;
   g_cand_lo = 0; g_cand_hi = 0; g_cand_lo_bar = 0; g_cand_hi_bar = 0;
   g_prev_h = 0; g_prev_l = 0;
}

//+------------------------------------------------------------------+
//| OnCalculate                                                       |
//| Arrays: default non-series, index 0=oldest.                       |
//| We use series mode: index 0=newest, N-1=oldest.                   |
//+------------------------------------------------------------------+
int OnCalculate(const int rates_total,
                const int prev_calculated,
                const datetime &time[],
                const double &open[],
                const double &high[],
                const double &low[],
                const double &close[],
                const long &tick_volume[],
                const long &volume[],
                const int &spread[])
{
   if(rates_total < 3) return 0;

   // set all input arrays as series (0=newest)
   ArraySetAsSeries(time, true);
   ArraySetAsSeries(high, true);
   ArraySetAsSeries(low,  true);

   int last = rates_total - 1;  // oldest bar index

   if(prev_calculated == 0)
   {
      // full recalc
      ObjectsDeleteAll(0, "FS_");
      g_cnt = 0;
      ResetAll();
      ArrayInitialize(g_buf, EMPTY_VALUE);
      ArrayInitialize(g_clr, 0);

      // init from oldest bar
      g_prev_h = high[last];
      g_prev_l = low[last];

      // direction from 2nd bar vs 1st bar
      int second = last - 1;
      if(high[second] > high[last])
      {
         g_state = BULL_CONT;
         g_fl = low[last]; g_fl_bar = last;
      }
      else
      {
         g_state = BEAR_CONT;
         g_fh = high[last]; g_fh_bar = last;
      }

      g_buf[last] = IsBull() ? high[last] : low[last];
      g_clr[last] = IsBull() ? 0.0 : 1.0;

      // iterate old → new: index goes from (last-1) down to 0
      for(int i = last - 1; i >= 0; i--)
      {
         ProcessBar(i, high[i], low[i]);

         g_buf[i] = IsBull() ? high[i] : low[i];
         g_clr[i] = IsBull() ? 0.0 : 1.0;

         g_prev_h = high[i];
         g_prev_l = low[i];
      }
   }
   else
   {
      // incremental: new bars only
      int limit = rates_total - prev_calculated;
      if(limit == 0) limit = 1;  // update current bar

      for(int i = limit - 1; i >= 0; i--)
      {
         // for bar 0 on tick update, don't re-process state (avoid flip-flop)
         if(i == 0 && prev_calculated == rates_total)
         {
            g_buf[0] = IsBull() ? high[0] : low[0];
            g_clr[0] = IsBull() ? 0.0 : 1.0;
            break;
         }

         ProcessBar(i, high[i], low[i]);

         g_buf[i] = IsBull() ? high[i] : low[i];
         g_clr[i] = IsBull() ? 0.0 : 1.0;

         g_prev_h = high[i];
         g_prev_l = low[i];
      }
   }

   ChartRedraw(0);
   return rates_total;
}
//+------------------------------------------------------------------+
