#include "orbit.qh"

#include "dialog_settings.qh"
#include "checkbox.qh"
#include "commandbutton.qh"
#include "slider.qh"
#include "tabcontroller.qh"
#include "textlabel.qh"
#include "textslider.qh"
#include "topictab.qh"
#include "../item/modalcontroller.qh"

entity Orbit_pageStep(entity me, entity from, bool down);
void Orbit_pageEnsureVisible(entity me, entity e);

// Orbit: pantalla de Ajustes.
// El marco (XonoticSettingsDialog) ocupa toda la pantalla: cabecera, pestañas
// propias y pie con ESC. Cada página XonoticOrbitPage toma un panel clásico,
// hecho con la cuadrícula TR/TD, y coloca sus controles en filas a lo ancho
// con desplazamiento; a la derecha muestra el detalle del ajuste elegido:
// qué hace, su valor, el valor por defecto, cuándo se aplica y qué valor le
// da cada preajuste de calidad (leído de los effects-*.cfg del juego).

// ---------------------------------------------------------------- marco
// (cabecera, pestañas y pie: XonoticOrbitDialog en orbit_frame.qc)

void XonoticSettingsDialog_orbitDrawHints(entity me)
{
	float hx = ORBIT_W - 56 - 300;
	hx = Orbit_drawHint(me, hx, 857, "↑ ↓", _("SELECT"), 0);
	Orbit_drawHint(me, hx, 857, "← →", _("CHANGE"), 0);
}

// página que se ve ahora (la pestaña, o el tema elegido dentro de ella)
entity Orbit_settingsPage(entity me)
{
	entity tab = Orbit_frameTop(me);
	if (tab && tab.currentItem)
		tab = tab.currentItem;
	return ((tab && tab.instanceOfXonoticOrbitPage) ? tab : NULL);
}

float XonoticSettingsDialog_keyDown(entity me, float key, float ascii, float shift)
{
	bool left = (key == K_LEFTARROW || key == K_KP_LEFTARROW);
	bool right = (key == K_RIGHTARROW || key == K_KP_RIGHTARROW);
	bool up = (key == K_UPARROW || key == K_KP_UPARROW);
	bool down = (key == K_DOWNARROW || key == K_KP_DOWNARROW);
	bool page = (key == K_PGUP || key == K_KP_PGUP || key == K_PGDN || key == K_KP_PGDN);
	bool enter = (key == K_ENTER || key == K_KP_ENTER);
	entity top = Orbit_frameTop(me);
	entity pg = Orbit_settingsPage(me);
	entity topics = ((top && top.topicList) ? top.topicList : NULL);
	entity deep = me;
	while (deep.focusedChild)
		deep = deep.focusedChild;

	// en el primer tema, arriba sube a las pestañas (la lista se quedaría con la tecla)
	if (up && topics && deep == topics && topics.selectedItem <= 0 && top.tabSelectingButton)
	{
		me.setFocus(me, top.tabSelectingButton);
		return 1;
	}
	if (SUPER(XonoticOrbitDialog).keyDown(me, key, ascii, shift))
		return 1;

	entity f = me.focusedChild;
	deep = me;
	while (deep.focusedChild)
		deep = deep.focusedChild;
	bool inPage = (pg && Orbit_isInside(deep, pg));
	bool inTopics = (topics && deep == topics);
	bool onTab = (f && f.orbitKind == ORBIT_TAB);

	// en las pestañas, izquierda y derecha cambian de pestaña
	if (onTab && (left || right))
	{
		entity n = (right ? f.nextSibling : f.prevSibling);
		if (n && n.orbitKind == ORBIT_TAB)
		{
			me.setFocus(me, n);
			n.onClick(n, n.onClickEntity);
		}
		return 1;
	}
	// arriba, si nadie la usó (primera fila, nada elegido, controles sin filas): a las pestañas
	if (up && !onTab && top && top.tabSelectingButton)
	{
		me.setFocus(me, top.tabSelectingButton);
		return 1;
	}
	// desde las pestañas, abajo baja a la lista de temas si la hay
	if (down && onTab && topics)
	{
		Orbit_focusPath(me, topics);
		return 1;
	}
	// izquierda desde la página: a la lista de temas
	if (left && inPage && topics)
	{
		Orbit_focusPath(me, topics);
		return 1;
	}
	// derecha o Enter desde la lista de temas: a la primera fila de la página
	if ((right || enter) && inTopics && pg)
	{
		Orbit_focusPath(me, pg);
		entity first = Orbit_pageStep(pg, NULL, true);
		if (first)
		{
			pg.setFocus(pg, first);
			Orbit_pageEnsureVisible(pg, first);
		}
		return 1;
	}
	// fuera de la página, abajo y las teclas de página entran en ella
	if ((down || page) && pg && !inPage)
	{
		Orbit_focusPath(me, pg);
		return pg.keyDown(pg, key, ascii, shift);
	}
	// pestañas que todavía no son páginas Orbit: abajo va al primer control
	if (down && top && !pg && (onTab || deep == top || deep == me))
	{
		entity e = Orbit_firstFocusable(top);
		if (e)
			Orbit_focusPath(me, e);
		return 1;
	}
	return 0;
}

// ---------------------------------------------------------------- páginas

void XonoticOrbitPage_addItemSimple(entity me, float row, float col, float rowspan, float colspan, entity e, vector v)
{
	SUPER(XonoticOrbitPage).addItemSimple(me, row, col, rowspan, colspan, e, v);
	if (e.instanceOfXonoticCommandButton && (e.flags & COMMANDBUTTON_APPLY))
	{
		// el botón «Aplicar» va al pie del panel de detalle
		me.orbitApply = e;
		e.orbitGridRun = -1;
		return;
	}
	if (me.firstColumn != me.orbitLastFirst)
	{
		me.orbitLastFirst = me.firstColumn;
		++me.orbitRuns;
	}
	e.orbitGridRun = me.orbitRuns;
	e.orbitGridRow = row;
	e.orbitGridCol = col;
	e.orbitGridRowspan = rowspan;
	e.orbitGridColspan = colspan;
	e.orbitGridFirst = me.firstColumn;
	e.orbitGridHeader = (e.instanceOfXonoticTextLabel && e.isBold && e.align == 0.5);
}

// ordena los controles en filas (una sola vez: los paneles no cambian)
void Orbit_pageBuild(entity me)
{
	entity e, c;
	for (e = me.firstChild; e; e = e.nextSibling)
	{
		if (e.orbitGridRun <= 0)
			continue;
		float ext = 0.001;
		for (c = me.firstChild; c; c = c.nextSibling)
			if (c.orbitGridRun == e.orbitGridRun)
				ext = max(ext, c.orbitGridCol + c.orbitGridColspan - c.orbitGridFirst);
		e.orbitGridExtent = ext;
		e.orbitRowKey = e.orbitGridRun * 1000 + floor(e.orbitGridRow * 10 + 0.5);
	}

	int n = 0;
	float last = -1;
	for (;;)
	{
		float best = 1000000;
		for (e = me.firstChild; e; e = e.nextSibling)
			if (e.orbitGridRun > 0 && e.orbitRowKey > last && e.orbitRowKey < best)
				best = e.orbitRowKey;
		if (best >= 1000000)
			break;
		for (e = me.firstChild; e; e = e.nextSibling)
			if (e.orbitGridRun > 0 && e.orbitRowKey == best)
				e.orbitRowIdx = n;
		++n;
		last = best;
	}

	float y = 0, prevRow = 0;
	int prevRun = 0;
	for (int i = 0; i < n; ++i)
	{
		entity lead = NULL;
		bool header = false;
		float span = 1;
		for (e = me.firstChild; e; e = e.nextSibling)
		{
			if (e.orbitGridRun <= 0 || e.orbitRowIdx != i)
				continue;
			if (!lead)
				lead = e;
			if (e.orbitGridHeader)
				header = true;
			span = max(span, e.orbitGridRowspan);
		}
		if (i > 0)
		{
			if (lead.orbitGridRun != prevRun)
				y += 22; // otro tramo de la cuadrícula
			else
				y += 6 + 10 * bound(0, lead.orbitGridRow - prevRow - 1, 2); // filas vacías: un respiro
			if (header)
				y += 14;
		}
		float h = (header ? 40 : 46 * span + 6 * (span - 1));
		// ¿empieza con una etiqueta seguida de algo más?
		entity leftmost = NULL;
		int nInRow = 0;
		for (e = me.firstChild; e; e = e.nextSibling)
		{
			if (e.orbitGridRun <= 0 || e.orbitRowIdx != i)
				continue;
			++nInRow;
			if (!leftmost || e.orbitGridCol < leftmost.orbitGridCol)
				leftmost = e;
		}
		float split = 0;
		if (!header && nInRow > 1 && leftmost.instanceOfXonoticTextLabel && !leftmost.instanceOfButton)
			split = (leftmost.orbitGridCol + leftmost.orbitGridColspan - leftmost.orbitGridFirst) / leftmost.orbitGridExtent;
		if (split >= 0.95)
			split = 0;
		for (e = me.firstChild; e; e = e.nextSibling)
		{
			if (e.orbitGridRun <= 0 || e.orbitRowIdx != i)
				continue;
			e.orbitRowY = y;
			e.orbitRowH = h;
			e.orbitRowLead = (e == lead);
			e.orbitRowHeader = header;
			e.orbitRowSplit = split;
		}
		y += h;
		prevRow = lead.orbitGridRow + span - 1;
		prevRun = lead.orbitGridRun;
	}
	me.orbitContentH = y;
	me.orbitBuilt = true;
}

void XonoticOrbitPage_resizeNotify(entity me, vector relOrigin, vector relSize, vector absOrigin, vector absSize)
{
	me.orbitRelOrigin = relOrigin;
	me.orbitRelSize = relSize;
	me.orbitAbsOrigin = absOrigin;
	me.orbitAbsSize = absSize;
	if (absSize.x <= 0 || absSize.y <= 0)
	{
		SUPER(XonoticOrbitPage).resizeNotify(me, relOrigin, relSize, absOrigin, absSize);
		return;
	}
	if (!me.orbitBuilt)
		Orbit_pageBuild(me);

	me.size = absSize;
	float k = orbit_pageScale;
	if (k <= 0)
		k = min(absSize.y / ORBIT_H, absSize.x / ORBIT_W);
	me.orbitScale = k;
	me.orbitOrigin = '0 0 0';
	float W = absSize.x / k, H = absSize.y / k;
	float detW = bound(320, W * 0.36, 500);
	me.orbitDetW = detW;
	me.orbitDetX = W - detW;
	me.orbitListW = W - detW - 36;
	me.orbitViewH = H;
	me.orbitScrollMax = max(0, me.orbitContentH - H);
	me.orbitScroll = bound(0, me.orbitScroll, me.orbitScrollMax);

	float x0 = 22, x1 = me.orbitListW - 18 - ((me.orbitScrollMax > 0) ? 14 : 0);
	for (entity e = me.firstChild; e; e = e.nextSibling)
	{
		if (e.orbitGridRun <= 0)
			continue;
		float f0 = bound(0, (e.orbitGridCol - e.orbitGridFirst) / e.orbitGridExtent, 1);
		float f1 = bound(0, (e.orbitGridCol + e.orbitGridColspan - e.orbitGridFirst) / e.orbitGridExtent, 1);
		float ex0 = x0 + f0 * (x1 - x0);
		float ex1 = x0 + f1 * (x1 - x0);
		if (e.orbitRowSplit > 0)
		{
			float sp = e.orbitRowSplit;
			float split = max(x0 + sp * (x1 - x0), x0 + 300);
			if (f0 < sp - 0.001)
				ex1 = split; // la etiqueta
			else
			{
				float g = split + 8;
				ex0 = g + (f0 - sp) / (1 - sp) * (x1 - g);
				ex1 = g + (f1 - sp) / (1 - sp) * (x1 - g);
			}
		}
		float ch = ((e.orbitGridRowspan > 1) ? e.orbitRowH - 10 : 34);
		float ey = e.orbitRowY - me.orbitScroll + 0.5 * (e.orbitRowH - ch);
		Orbit_place(me, e, ex0, ey, max(8, ex1 - ex0 - 6), ch);
	}
	if (me.orbitApply)
		Orbit_place(me, me.orbitApply, me.orbitDetX + 32, H - 32 - 44, detW - 64, 44);

	SUPER(XonoticOrbitPage).resizeNotify(me, relOrigin, relSize, absOrigin, absSize);
}

void Orbit_pageScrollTo(entity me, float s)
{
	s = bound(0, s, me.orbitScrollMax);
	if (s == me.orbitScroll)
		return;
	me.orbitScroll = s;
	me.resizeNotify(me, me.orbitRelOrigin, me.orbitRelSize, me.orbitAbsOrigin, me.orbitAbsSize);
}

void Orbit_pageEnsureVisible(entity me, entity e)
{
	if (e.orbitGridRun <= 0)
		return;
	float top = e.orbitRowY - 10, bot = e.orbitRowY + e.orbitRowH + 10;
	if (top < me.orbitScroll)
		Orbit_pageScrollTo(me, top);
	else if (bot > me.orbitScroll + me.orbitViewH)
		Orbit_pageScrollTo(me, bot - me.orbitViewH);
}

float Orbit_pageX(entity e)
{
	return (e.orbitGridCol - e.orbitGridFirst) / e.orbitGridExtent;
}

bool Orbit_pageUsable(entity e)
{
	return (e.orbitGridRun > 0 && e.focusable && !e.disabled);
}

// fila siguiente (o anterior) con algún control usable; en ella, el control
// más cercano en horizontal al que estaba elegido
entity Orbit_pageStep(entity me, entity from, bool down)
{
	int cur = (down ? -1 : 100000);
	float fx = 0;
	bool hasFrom = (from && from.orbitGridRun > 0);
	if (hasFrom)
	{
		cur = from.orbitRowIdx;
		fx = Orbit_pageX(from);
	}
	entity e;
	int target = (down ? 100000 : -1);
	for (e = me.firstChild; e; e = e.nextSibling)
	{
		if (!Orbit_pageUsable(e))
			continue;
		if (down ? (e.orbitRowIdx > cur && e.orbitRowIdx < target) : (e.orbitRowIdx < cur && e.orbitRowIdx > target))
			target = e.orbitRowIdx;
	}
	entity best = NULL;
	float bd = 100000;
	for (e = me.firstChild; e; e = e.nextSibling)
	{
		if (!Orbit_pageUsable(e) || e.orbitRowIdx != target)
			continue;
		float d = (hasFrom ? fabs(Orbit_pageX(e) - fx) : Orbit_pageX(e));
		if (d < bd)
		{
			best = e;
			bd = d;
		}
	}
	return best;
}

// control anterior o siguiente dentro de la misma fila
entity Orbit_pageStepH(entity me, entity from, bool right)
{
	if (!from || from.orbitGridRun <= 0)
		return NULL;
	float fx = Orbit_pageX(from);
	entity best = NULL;
	float bd = 100000;
	for (entity e = me.firstChild; e; e = e.nextSibling)
	{
		if (e == from || !Orbit_pageUsable(e) || e.orbitRowIdx != from.orbitRowIdx)
			continue;
		float d = Orbit_pageX(e) - fx;
		if (right ? (d > 0 && d < bd) : (d < 0 && -d < bd))
		{
			best = e;
			bd = fabs(d);
		}
	}
	return best;
}

float XonoticOrbitPage_keyDown(entity me, float key, float ascii, float shift)
{
	if (me.orbitScrollMax > 0 && (key == K_MWHEELUP || key == K_MWHEELDOWN))
	{
		Orbit_pageScrollTo(me, me.orbitScroll + ((key == K_MWHEELUP) ? -92 : 92));
		return 1;
	}
	entity f = me.focusedChild;
	if (f && f.keyDown(f, key, ascii, shift))
		return 1;
	if (key == K_UPARROW || key == K_KP_UPARROW || key == K_DOWNARROW || key == K_KP_DOWNARROW)
	{
		bool down = (key == K_DOWNARROW || key == K_KP_DOWNARROW);
		if (!down && !(f && f.orbitGridRun > 0))
		{
			Orbit_pageScrollTo(me, 0);
			return 0;
		}
		entity n = Orbit_pageStep(me, f, down);
		if (n)
		{
			me.setFocus(me, n);
			Orbit_pageEnsureVisible(me, n);
			return 1;
		}
		if (down)
			return 1;
		Orbit_pageScrollTo(me, 0);
		return 0; // arriba del todo: el marco pasa a las pestañas
	}
	if (key == K_LEFTARROW || key == K_KP_LEFTARROW || key == K_RIGHTARROW || key == K_KP_RIGHTARROW)
	{
		// los deslizadores ya usaron la tecla; las casillas y botones se mueven por la fila
		entity h = Orbit_pageStepH(me, f, (key == K_RIGHTARROW || key == K_KP_RIGHTARROW));
		if (h)
		{
			me.setFocus(me, h);
			return 1;
		}
		return 0; // al borde: el marco pasa a la lista de temas
	}
	if (key == K_PGUP || key == K_KP_PGUP || key == K_PGDN || key == K_KP_PGDN)
	{
		bool up = (key == K_PGUP || key == K_KP_PGUP);
		Orbit_pageScrollTo(me, me.orbitScroll + (up ? -1 : 1) * 0.8 * me.orbitViewH);
		return 1;
	}
	return SUPER(XonoticOrbitPage).keyDown(me, key, ascii, shift);
}

// ---- detalle del ajuste

string Orbit_presetRead(string file, string cv)
{
	float fh = fopen(file, FILE_READ);
	if (fh < 0)
		return "";
	string v = "";
	for (string s; (s = fgets(fh)); )
	{
		if (tokenize_console(s) >= 2 && argv(0) == cv)
			v = argv(1);
	}
	fclose(fh);
	return v;
}

void Orbit_pageLoadPresets(entity me, string cv)
{
	string v0 = "", v1 = "", v2 = "", v3 = "", v4 = "";
	if (cv != "")
	{
		v0 = Orbit_presetRead("effects-low.cfg", cv);
		v1 = Orbit_presetRead("effects-med.cfg", cv);
		v2 = Orbit_presetRead("effects-normal.cfg", cv);
		v3 = Orbit_presetRead("effects-high.cfg", cv);
		v4 = Orbit_presetRead("effects-ultra.cfg", cv);
	}
	strcpy(me.orbitPreset0, v0);
	strcpy(me.orbitPreset1, v1);
	strcpy(me.orbitPreset2, v2);
	strcpy(me.orbitPreset3, v3);
	strcpy(me.orbitPreset4, v4);
	me.orbitPresetAny = (v0 != "" || v1 != "" || v2 != "" || v3 != "" || v4 != "");
}

string Orbit_pagePreset(entity me, int i)
{
	switch (i)
	{
		case 0: return me.orbitPreset0;
		case 1: return me.orbitPreset1;
		case 2: return me.orbitPreset2;
		case 3: return me.orbitPreset3;
		default: return me.orbitPreset4;
	}
}

string Orbit_presetName(int i)
{
	switch (i)
	{
		case 0: return ZCTX(_("PRE^Low"));
		case 1: return ZCTX(_("PRE^Medium"));
		case 2: return ZCTX(_("PRE^Normal"));
		case 3: return ZCTX(_("PRE^High"));
		default: return ZCTX(_("PRE^Ultra"));
	}
}

// texto que el control mostraría para el valor v de su variable
string Orbit_valueText(entity d, string v)
{
	if (v == "")
		return "—";
	if (d.instanceOfXonoticCheckBox)
	{
		float m = (d.yesValue + d.noValue) * 0.5;
		return (((stof(v) - m) / (d.yesValue - m) > 0) ? _("Yes") : _("No"));
	}
	if (d.instanceOfTextSlider)
	{
		int i;
		for (i = 0; i < d.nValues; ++i)
			if (d.valueToIdentifier(d, i) == v)
				return d.valueToText(d, i);
		if (strstrofs("-.0123456789", substring(v, 0, 1), 0) >= 0)
			for (i = 0; i < d.nValues; ++i)
				if (stof(d.valueToIdentifier(d, i)) == stof(v))
					return d.valueToText(d, i);
		return v;
	}
	if (d.instanceOfMixedSlider)
	{
		float nv = stof(v);
		for (int j = 0; j < d.nValues; ++j)
			if (d.valueToNumberIdentifier(d, j) == nv)
				return d.valueToText(d, j);
		return v;
	}
	if (d.instanceOfSlider)
		return d.valueToText(d, stof(v));
	return v;
}

string Orbit_valueNow(entity d)
{
	if (d.instanceOfXonoticCheckBox)
		return (d.checked ? _("Yes") : _("No"));
	if (d.instanceOfSlider) // también TextSlider
		return d.valueToText(d, d.value);
	return cvar_string(d.controlledCvar);
}

// nombre del ajuste: el texto de la casilla o del botón, o la etiqueta a su izquierda
string Orbit_settingTitle(entity me, entity d)
{
	string s;
	if (d.instanceOfButton)
		s = d.text;
	else
	{
		entity lbl = NULL;
		for (entity e = me.firstChild; e; e = e.nextSibling)
		{
			if (e == d || e.orbitGridRun <= 0 || e.orbitRowIdx != d.orbitRowIdx)
				continue;
			if (!e.instanceOfXonoticTextLabel || e.orbitGridHeader || e.orbitGridCol > d.orbitGridCol)
				continue;
			if (!lbl || e.orbitGridCol > lbl.orbitGridCol)
				lbl = e;
		}
		s = (lbl ? lbl.text : d.controlledCvar);
	}
	if (substring(s, strlen(s) - 1, 1) == ":")
		s = substring(s, 0, strlen(s) - 1);
	return s;
}

float Orbit_pageInfoRow(entity me, float x, float w, float y, string label, string val)
{
	float k = me.orbitScale;
	vector fs = Orbit_size(me, 12, 12);
	Orbit_drawSpaced(Orbit_pos(me, x, y + 4), label, fs, ORBIT_C_LABEL, 1, 2 * k / me.size.x);
	fs = Orbit_size(me, 17, 17);
	string s = draw_TextShortenToWidth(val, Orbit_size(me, w * 0.6, 0).x, true, fs);
	float tw = draw_TextWidth(s, true, fs) * me.size.x / k;
	draw_Text(Orbit_pos(me, x + w - tw, y), s, fs, ORBIT_C_ROW, 1, true);
	Orbit_fillPx(me, x, y + 28, w, 1, ORBIT_C_LINE, 0.2);
	return y + 38;
}

float Orbit_pageText(entity me, float x, float w, float y, string txt, float maxLines)
{
	vector fs = Orbit_size(me, 16, 16);
	float maxw = Orbit_size(me, w, 0).x;
	float lines = 0;
	int n = tokenizebyseparator(txt, "\n");
	for (int j = 0; j < n && lines < maxLines; ++j)
	{
		if (argv(j) == "")
		{
			y += 10;
			continue;
		}
		for (getWrappedLine_remaining = argv(j); getWrappedLine_remaining && lines < maxLines; ++lines)
		{
			string s = getWrappedLine(maxw, fs, draw_TextWidth_WithColors);
			draw_Text(Orbit_pos(me, x, y), s, fs, ORBIT_C_DESC, 1, true);
			y += 23;
		}
	}
	return y;
}

void Orbit_pageDrawDetail(entity me)
{
	float k = me.orbitScale;
	float sp = k / me.size.x;
	float X = me.orbitDetX, W = me.orbitDetW, H = me.orbitViewH;
	float B = 56, inset = B * 20 / 128;
	draw_BorderPicture(Orbit_pos(me, X - inset, -inset), strcat(ORBIT_GFX, "panel"), Orbit_size(me, W + 2 * inset, H + 2 * inset), '1 1 1', 1, Orbit_size(me, B, B));
	Orbit_drawBracket(me, X - 10, -10, 1, 1);
	Orbit_drawBracket(me, X + W + 10, H + 10, -1, -1);

	float x = X + 34, w = W - 68, y = 32;
	vector fs = Orbit_size(me, 13, 13);
	Orbit_drawSpaced(Orbit_pos(me, x, y), _("DETAILS"), fs, ORBIT_C_KICKER, 1, 4 * sp);

	entity d = me.orbitDetItem;
	string ttl, dsc, cvn = "";
	if (d)
	{
		ttl = Orbit_settingTitle(me, d);
		cvn = d.controlledCvar;
		dsc = d.tooltip;
		if (dsc == "" && !d.orbitNoDesc && cvn != "" && prvm_language != "en")
		{
			string ed = cvar_description(cvn);
			if (ed != "" && ed != "custom cvar")
				dsc = strcat(_("Engine description (in English):"), "\n", ed);
		}
	}
	else
	{
		// todavía no se eligió nada: se describe la página
		ttl = me.title;
		if ((ttl == "" || ttl == "Form1") && me.tabSelectingButton)
			ttl = me.tabSelectingButton.orbitTitle;
		dsc = me.titleTooltip;
		if (dsc == "")
			dsc = _("Point at a setting to see what it does.");
		else
			dsc = strcat(dsc, "\n\n", _("Point at a setting to see what it does."));
	}
	if (cvn != "")
	{
		string c = draw_TextShortenToWidth(cvn, Orbit_size(me, w * 0.6, 0).x, false, fs);
		float cw = draw_TextWidth(c, false, fs) * me.size.x / k;
		draw_Text(Orbit_pos(me, x + w - cw, y), c, fs, ORBIT_C_SUB, 0.9, false);
	}
	y += 30;

	draw_beginBoldFont();
	fs = Orbit_size(me, 25, 25);
	float tl = 0;
	for (getWrappedLine_remaining = ttl; getWrappedLine_remaining && tl < 2; ++tl)
	{
		string ln = getWrappedLine(Orbit_size(me, w, 0).x, fs, draw_TextWidth_WithColors);
		if (tl == 1 && getWrappedLine_remaining)
			ln = draw_TextShortenToWidth(strcat(ln, " ", getWrappedLine_remaining), Orbit_size(me, w, 0).x, true, fs);
		draw_Text(Orbit_pos(me, x, y), ln, fs, '1 1 1', 1, true);
		y += 31;
	}
	getWrappedLine_remaining = string_null;
	draw_endBoldFont();
	y += 9;
	Orbit_fillPx(me, x, y, 44, 3, ORBIT_C_ORANGE, 1);
	y += 20;

	if (dsc != "")
		y = Orbit_pageText(me, x, w, y, dsc, 6) + 16;
	if (!d)
		return;

	if (cvn != "")
	{
		y = Orbit_pageInfoRow(me, x, w, y, _("CURRENT"), Orbit_valueNow(d));
		y = Orbit_pageInfoRow(me, x, w, y, _("DEFAULT"), Orbit_valueText(d, cvar_defstring(cvn)));
	}
	if (cvn != "" || d.applyButton)
		y = Orbit_pageInfoRow(me, x, w, y, _("APPLIES"), (d.applyButton ? _("When you press Apply") : _("Immediately")));

	if (me.orbitPresetAny)
	{
		y += 10;
		fs = Orbit_size(me, 12, 12);
		Orbit_drawSpaced(Orbit_pos(me, x, y), _("QUALITY PRESETS"), fs, ORBIT_C_LABEL, 1, 2 * sp);
		y += 24;
		float gap = 6;
		float bw = (w - 4 * gap) / 5;
		string now = cvar_string(cvn);
		for (int i = 0; i < 5; ++i)
		{
			string pv = Orbit_pagePreset(me, i);
			bool on = (pv != "" && (pv == now || stof(pv) == stof(now)));
			float bx = x + i * (bw + gap);
			Orbit_fillPx(me, bx, y, bw, 56, (on ? '0.12 0.36 0.68' : '0.05 0.12 0.24'), (on ? 0.9 : 0.8));
			Orbit_fillPx(me, bx, y + 54, bw, 2, (on ? ORBIT_C_ORANGE : ORBIT_C_LINE), (on ? 1 : 0.3));
			fs = Orbit_size(me, 11, 11);
			string nm = draw_TextShortenToWidth(strtoupper(Orbit_presetName(i)), Orbit_size(me, bw - 8, 0).x, false, fs);
			float nw = draw_TextWidth(nm, false, fs) * me.size.x / k;
			draw_Text(Orbit_pos(me, bx + 0.5 * (bw - nw), y + 9), nm, fs, (on ? ORBIT_C_CTA_SUB : ORBIT_C_LABEL), 1, false);
			fs = Orbit_size(me, 15, 15);
			string vt = draw_TextShortenToWidth(((pv == "") ? "—" : Orbit_valueText(d, pv)), Orbit_size(me, bw - 8, 0).x, true, fs);
			float vw = draw_TextWidth(vt, true, fs) * me.size.x / k;
			draw_Text(Orbit_pos(me, bx + 0.5 * (bw - vw), y + 29), vt, fs, (on ? '1 1 1' : ORBIT_C_ROW), 1, true);
		}
	}
}

void Orbit_pageDrawHeader(entity me, entity lbl, float y)
{
	float k = me.orbitScale;
	vector fs = Orbit_size(me, 13, 13);
	Orbit_fillPx(me, 4, y + 17, 3, 13, ORBIT_C_ORANGE, 0.9);
	string t = strtoupper(lbl.text);
	if (substring(t, strlen(t) - 1, 1) == ":")
		t = substring(t, 0, strlen(t) - 1);
	float w = Orbit_drawSpaced(Orbit_pos(me, 18, y + 17), t, fs, ORBIT_C_LABEL, 1, 3 * k / me.size.x) * me.size.x / k;
	float lx = 18 + w + 16;
	Orbit_fillPx(me, lx, y + 23, me.orbitListW - lx - 8, 1, ORBIT_C_LINE, 0.3);
}

void XonoticOrbitPage_draw(entity me)
{
	entity e, f = me.focusedChild;

	// el detalle sigue al control enfocado y se queda al salir el ratón
	if (f && f.orbitGridRun > 0 && f != me.orbitDetItem)
	{
		me.orbitDetItem = f;
		Orbit_pageLoadPresets(me, f.controlledCvar);
	}

	float LW = me.orbitListW, VH = me.orbitViewH, S = me.orbitScroll;
	float barW = ((me.orbitScrollMax > 0) ? 14 : 0);

	draw_SetClipRect(Orbit_pos(me, 0, 0), Orbit_size(me, LW, VH));
	for (e = me.firstChild; e; e = e.nextSibling)
	{
		if (e.orbitGridRun <= 0 || !e.orbitRowLead)
			continue;
		float y = e.orbitRowY - S;
		if (y + e.orbitRowH < 0 || y > VH)
			continue;
		if (e.orbitRowHeader)
			Orbit_pageDrawHeader(me, e, y);
		else
		{
			bool hot = (f && f.orbitGridRun > 0 && f.orbitRowIdx == e.orbitRowIdx);
			draw_ButtonPicture(Orbit_pos(me, 0, y), strcat(ORBIT_GFX, (hot ? "setrow_f" : "setrow_n")), Orbit_size(me, LW - barW, e.orbitRowH), '1 1 1', 1);
		}
	}
	me.focusable = false;
	for (e = me.firstChild; e; e = e.nextSibling)
	{
		if (e.focusable)
			me.focusable = true;
		if (e == me.orbitApply || e.orbitGridHeader || e.Container_alpha < 0.003)
			continue;
		me.enterSubitem(me, e);
		e.draw(e);
		me.leaveSubitem(me);
	}
	// sombra en el borde por donde siguen las filas
	if (me.orbitScrollMax > 0)
		for (int i = 0; i < 12; ++i)
		{
			float fa = 0.0625 * (12 - i);
			if (S > 0.5)
				Orbit_fillPx(me, 0, i * 3, LW - barW, 3, '0.01 0.03 0.07', fa);
			if (S < me.orbitScrollMax - 0.5)
				Orbit_fillPx(me, 0, VH - (i + 1) * 3, LW - barW, 3, '0.01 0.03 0.07', fa);
		}
	draw_ClearClip();

	if (me.orbitScrollMax > 0)
	{
		float th = max(40, VH * VH / me.orbitContentH);
		float ty = (VH - th) * S / me.orbitScrollMax;
		Orbit_fillPx(me, LW - 6, 0, 2, VH, ORBIT_C_LINE, 0.2);
		Orbit_fillPx(me, LW - 8, ty, 6, th, ORBIT_C_LINE, 0.8);
	}

	Orbit_pageDrawDetail(me);
	if (me.orbitApply && me.orbitApply.Container_alpha >= 0.003)
	{
		me.enterSubitem(me, me.orbitApply);
		me.orbitApply.draw(me.orbitApply);
		me.leaveSubitem(me);
	}
}
