//+------------------------------------------------------------------+
//|              HA_EMA30_SAR_Arrows.mq5                            |
//+------------------------------------------------------------------+
#property indicator_chart_window
#property indicator_buffers 6
#property indicator_plots   2

//--- Plot BUY
#property indicator_label1  "BUY"
#property indicator_type1   DRAW_ARROW
#property indicator_color1  clrLime
#property indicator_width1  2

//--- Plot SELL
#property indicator_label2  "SELL"
#property indicator_type2   DRAW_ARROW
#property indicator_color2  clrRed
#property indicator_width2  2

//--- Buffers
double BuyBuffer[];
double SellBuffer[];
double HA_Open[], HA_Close[], HA_High[], HA_Low[];

//--- Inputs
input double SAR_Step    = 0.02;
input double SAR_Max     = 0.2;
input int    EMA_Period  = 30;

//--- Handles
int emaHandle;
int sarHandle;

//+------------------------------------------------------------------+
int OnInit()
{
   SetIndexBuffer(0, BuyBuffer,  INDICATOR_DATA);
   SetIndexBuffer(1, SellBuffer, INDICATOR_DATA);
   SetIndexBuffer(2, HA_Open,    INDICATOR_CALCULATIONS);
   SetIndexBuffer(3, HA_Close,   INDICATOR_CALCULATIONS);
   SetIndexBuffer(4, HA_High,    INDICATOR_CALCULATIONS);
   SetIndexBuffer(5, HA_Low,     INDICATOR_CALCULATIONS);

   // FIX 1: NO usar ArraySetAsSeries en buffers de indicador.
   // El terminal los gestiona en orden NO-serie (index 0 = barra más antigua).
   // open/high/low/close de OnCalculate también son no-serie por defecto,
   // por lo que todos los índices coinciden correctamente.

   PlotIndexSetInteger(0, PLOT_ARROW, 233); // flecha arriba
   PlotIndexSetInteger(1, PLOT_ARROW, 234); // flecha abajo
   PlotIndexSetDouble(0,  PLOT_EMPTY_VALUE, EMPTY_VALUE);
   PlotIndexSetDouble(1,  PLOT_EMPTY_VALUE, EMPTY_VALUE);

   emaHandle = iMA(_Symbol, _Period, EMA_Period, 0, MODE_EMA, PRICE_CLOSE);
   if(emaHandle == INVALID_HANDLE) return(INIT_FAILED);

   sarHandle = iSAR(_Symbol, _Period, SAR_Step, SAR_Max);
   if(sarHandle == INVALID_HANDLE) return(INIT_FAILED);

   return(INIT_SUCCEEDED);
}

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
   // Necesitamos al menos 2 barras para calcular HA_Open[i] desde i-1
   if(rates_total < 2) return(0);

   // FIX 2: Copiar ema y sar SIN ArraySetAsSeries (no-serie),
   // para que ema[i] y sar[i] correspondan a la misma barra que close[i].
   double ema[], sar[];

   if(CopyBuffer(emaHandle, 0, 0, rates_total, ema) <= 0) return(0);
   if(CopyBuffer(sarHandle, 0, 0, rates_total, sar) <= 0) return(0);

   // Punto de inicio: recalcular desde la barra previa a la última calculada
   // Mínimo desde barra 1 porque accedemos a i-1 para HA_Open
   int start = (prev_calculated <= 1) ? 1 : prev_calculated - 1;

   for(int i = start; i < rates_total; i++)
   {
      // --- Heiken Ashi ---
      // FIX 3: Con indexación no-serie, i-1 es la barra ANTERIOR (más antigua),
      // que es la correcta para propagar HA_Open hacia adelante.
      HA_Close[i] = (open[i] + high[i] + low[i] + close[i]) / 4.0;
      HA_Open[i]  = (HA_Open[i-1] + HA_Close[i-1]) / 2.0;

      // HIGH: máximo entre high real, HA_Open y HA_Close
      double max1   = (high[i] > HA_Open[i]  ? high[i]  : HA_Open[i]);
      HA_High[i]    = (max1    > HA_Close[i]  ? max1     : HA_Close[i]);

      // LOW: mínimo entre low real, HA_Open y HA_Close
      double min1   = (low[i]  < HA_Open[i]   ? low[i]   : HA_Open[i]);
      HA_Low[i]     = (min1    < HA_Close[i]  ? min1     : HA_Close[i]);

      // --- Reset señales ---
      BuyBuffer[i]  = EMPTY_VALUE;
      SellBuffer[i] = EMPTY_VALUE;

      // --- Condiciones ---
      bool haBull        = HA_Close[i]  > HA_Open[i];
      bool haBear        = HA_Close[i]  < HA_Open[i];
      bool priceAboveEMA = close[i]     > ema[i];
      bool priceBelowEMA = close[i]     < ema[i];
      bool sarBelow      = sar[i]       < low[i];
      bool sarAbove      = sar[i]       > high[i];

      // --- Señales ---
      if(haBull && priceAboveEMA && sarBelow)
         BuyBuffer[i]  = low[i]  - (_Point * 5);

      if(haBear && priceBelowEMA && sarAbove)
         SellBuffer[i] = high[i] + (_Point * 5);
   }

   return(rates_total);
}
//+------------------------------------------------------------------+
