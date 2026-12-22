#include "orbit.qh"

#include "tabcontroller.qh"
#include "util.qh"
#include "../item/modalcontroller.qh"

// Orbit: marco común de los diálogos (XonoticOrbitDialog, declarado en orbit.qh).
//
// A pantalla completa: cabecera con la sección del inicio, pestañas propias,
// cuerpo en la zona central y pie con ESC. Compacto (orbitFullscreen = false):
// una placa con antetítulo, título y texto encima de los controles.
//
// Los controles clásicos del diálogo (hechos con la cuadrícula TR/TD) forman el
// «cuerpo»: se guardan sus posiciones originales y en cada cambio de tamaño se
// llevan a la zona central, así el contenido de siempre cabe en el marco nuevo.

float Orbit_screenScale()
{
	return min(conheight / ORBIT_H, max(conwidth, realconwidth) / ORBIT_MINW);
}

float Orbit_tabWidth(entity b)
{
	return 64 + 15 * strlen(b.orbitTitle);
}

entity Orbit_frameTab(entity frame, entity mc, string title, entity tab)
{
	if (mc.rows != tab.rows)
		error("Tab dialog height mismatch!");
	entity b = Orbit_makeButton(frame, ORBIT_TAB, 0);
	b.orbitTitle = title;
	frame.addItem(frame, b, '0 0 0', '0.1 0.05 0', 1);
	mc.addTab(mc, tab, b);
	return b;
}

void Orbit_frameBack_Click(entity btn, entity frame)
{
	frame.close(frame);
}

entity Orbit_frameBack(entity frame)
{
	entity b = Orbit_makeButton(frame, ORBIT_KEY, 0);
	b.orbitNumber = "ESC";
	b.orbitTitle = _("BACK");
	b.onClick = Orbit_frameBack_Click;
	b.onClickEntity = frame;
	frame.addItem(frame, b, '0 0 0', '0.1 0.05 0', 1);
	return b;
}

// pestaña que se ve ahora
entity Orbit_frameTop(entity me)
{
	entity mc = me.orbitTabs;
	entity tab = NULL;
	if (mc)
		for (entity e = mc.firstChild; e; e = e.nextSibling)
			if (e.ModalController_state == 1)
				tab = e;
	return tab;
}

// enfoca target y todos los contenedores entre top y target, de arriba abajo
void Orbit_focusPath(entity top, entity target)
{
	if (target == top || !target.parent)
		return;
	Orbit_focusPath(top, target.parent);
	entity p = target.parent;
	if (p.focusedChild != target)
	{
		p.savedFocus = NULL;
		p.setFocus(p, target);
	}
}

bool Orbit_isInside(entity e, entity box)
{
	for (; e; e = e.parent)
		if (e == box)
			return true;
	return false;
}

// primer control usable (sin contar los botones del marco)
entity Orbit_firstFocusable(entity c)
{
	for (entity e = c.firstChild; e; e = e.nextSibling)
		if (e.focusable && !e.disabled && e.Container_alpha >= 0.003 && e.orbitKind != ORBIT_TAB && e.orbitKind != ORBIT_KEY)
			return e;
	return NULL;
}

// mueve en horizontal un control del cuerpo (x relativa al diálogo, como en la cuadrícula)
void Orbit_bodyMoveX(entity me, entity e, float x)
{
	e.orbitBodyO.x = x;
	vector o = e.Container_origin;
	o.x = me.orbitRO.x + x * me.orbitRS.x;
	e.Container_origin = o;
}

bool Orbit_navUsable(entity e)
{
	return (e.focusable && !e.disabled && e.Container_alpha >= 0.003 && e.orbitKind != ORBIT_TAB && e.orbitKind != ORBIT_KEY);
}

// control enfocable de verdad dentro de e (e mismo si no es un contenedor)
entity Orbit_navLeaf(entity e)
{
	while (e && e.instanceOfContainer)
	{
		entity f = NULL;
		for (entity c = e.firstChild; c; c = c.nextSibling)
			if (Orbit_navUsable(c))
			{
				f = c;
				break;
			}
		if (!f)
			return NULL;
		e = f;
	}
	return e;
}

// el control de c más cercano a «from» en la dirección (dx, dy)
entity Orbit_navFind(entity c, entity from, float dx, float dy)
{
	vector fc = from.Container_origin + 0.5 * from.Container_size;
	entity best = NULL;
	float bestScore = 0;
	for (entity e = c.firstChild; e; e = e.nextSibling)
	{
		if (e == from || !Orbit_navUsable(e))
			continue;
		vector ec = e.Container_origin + 0.5 * e.Container_size;
		float ddx = (ec.x - fc.x) * c.size.x, ddy = (ec.y - fc.y) * c.size.y;
		float along = ddx * dx + ddy * dy;
		if (along < 1)
			continue;
		float score = along + 2 * (fabs(ddx * dy) + fabs(ddy * dx));
		if (!best || score < bestScore)
		{
			best = e;
			bestScore = score;
		}
	}
	return best;
}

// flechas entre controles: primero dentro del contenedor más cercano al
// control enfocado y, si allí no hay nada en esa dirección, en los de fuera
bool Orbit_navMove(entity me, entity box, float dx, float dy)
{
	entity deep = me;
	while (deep.focusedChild)
		deep = deep.focusedChild;
	if (deep == me || !Orbit_isInside(deep, box))
		return false;
	for (entity from = deep; from != box && from.parent; from = from.parent)
	{
		entity to = Orbit_navFind(from.parent, from, dx, dy);
		if (to)
			to = Orbit_navLeaf(to);
		if (to)
		{
			Orbit_focusPath(me, to);
			return true;
		}
	}
	return false;
}

void XonoticOrbitRootDialog_showNotify(entity me)
{
	SUPER(XonoticOrbitRootDialog).showNotify(me);
	loadAllCvars(me);
}

void XonoticOrbitRootDialog_close(entity me)
{
	m_goto(string_null, true);
}

string Orbit_frameHeading(entity me)
{
	if (me.orbitHeading != "")
		return me.orbitHeading;
	// pantalla completa: el nombre de la sección; placa compacta: su propio título
	if (me.orbitFullscreen && me.orbitSection >= 0 && orbit_nav[me.orbitSection])
		return orbit_nav[me.orbitSection].orbitTitle;
	return strtoupper(me.title);
}

void XonoticOrbitDialog_configureDialog(entity me)
{
	me.borderLines = 0; // sin barra de título ni botón de cerrar de la skin
	SUPER(XonoticOrbitDialog).configureDialog(me);
	if (me.border)
	{
		me.removeItem(me, me.border);
		me.border = NULL;
	}
	// compacto: «ESC CERRAR» arriba a la derecha, también para quien usa el ratón
	if (!me.orbitFullscreen && !me.orbitBack)
	{
		me.orbitBack = Orbit_frameBack(me);
		me.orbitBack.orbitTitle = _("CLOSE");
	}
	for (entity e = me.firstChild; e; e = e.nextSibling)
	{
		if (e.orbitKind == ORBIT_TAB || e.orbitKind == ORBIT_KEY)
			continue;
		e.orbitInBody = true;
		e.orbitBodyO = e.Container_origin;
		e.orbitBodyS = e.Container_size;
	}
	// compacto: sitio para la cabecera encima de los controles
	if (!me.orbitFullscreen)
		me.intendedHeight += (me.orbitHeadH + 24) * Orbit_screenScale() / conheight;
}

void XonoticOrbitDialog_resizeNotify(entity me, vector relOrigin, vector relSize, vector absOrigin, vector absSize)
{
	me.size = absSize;
	float k, bx, by, bw, bh;
	if (me.orbitFullscreen)
	{
		k = Orbit_fitScale(absSize);
		float fw = Orbit_fitWidth(absSize, k);
		me.orbitW = fw;
		me.orbitScale = k;
		me.orbitOrigin = eX * (0.5 * (absSize.x - fw * k)) + eY * (0.5 * (absSize.y - ORBIT_H * k));
		orbit_pageScale = k;
		float x = 56;
		for (entity e = me.firstChild; e; e = e.nextSibling)
		{
			if (e.orbitKind != ORBIT_TAB)
				continue;
			float w = Orbit_tabWidth(e);
			Orbit_place(me, e, x, 150, w, 46);
			x += w + 10;
		}
		if (me.orbitBack)
			Orbit_place(me, me.orbitBack, 56, 846, 240, 40);
		by = (me.orbitTabs ? 226 : 150);
		bh = 810 - by;
		bw = fw - 112;
		if (me.orbitBodyW > 0 && me.orbitBodyW < bw)
			bw = me.orbitBodyW;
		bx = 0.5 * (fw - bw);
	}
	else
	{
		k = Orbit_screenScale();
		me.orbitScale = k;
		me.orbitOrigin = '0 0 0';
		bx = 24;
		by = me.orbitHeadH;
		bw = absSize.x / k - 48;
		bh = absSize.y / k - by - 16;
		if (me.orbitBack)
			Orbit_place(me, me.orbitBack, absSize.x / k - 22 - 168, 14, 168, 30);
	}
	vector ro = Orbit_pos(me, bx, by), rs = Orbit_size(me, bw, bh);
	me.orbitRO = ro;
	me.orbitRS = rs;
	for (entity e = me.firstChild; e; e = e.nextSibling)
	{
		if (!e.orbitInBody)
			continue;
		vector o = '0 0 0', s = '0 0 0';
		o.x = ro.x + e.orbitBodyO.x * rs.x;
		o.y = ro.y + e.orbitBodyO.y * rs.y;
		s.x = e.orbitBodyS.x * rs.x;
		s.y = e.orbitBodyS.y * rs.y;
		e.Container_origin = o;
		e.Container_size = s;
	}
	SUPER(XonoticOrbitDialog).resizeNotify(me, relOrigin, relSize, absOrigin, absSize);
}

// tarjeta de fondo detrás de un grupo de controles, en filas y columnas de la
// cuadrícula del diálogo o de la pestaña (me)
void Orbit_drawCard(entity me, float row, float col, float rows, float cols)
{
	vector o = me.itemOrigin, s = '0 0 0';
	o.x += col * me.itemSpacing.x;
	o.y += row * me.itemSpacing.y;
	s.x = cols * me.itemSpacing.x - (me.itemSpacing.x - me.itemSize.x);
	s.y = rows * me.itemSpacing.y - (me.itemSpacing.y - me.itemSize.y);
	if (me.instanceOfXonoticOrbitDialog)
	{
		// el cuerpo del marco está recolocado en la zona central
		o.x = me.orbitRO.x + o.x * me.orbitRS.x;
		o.y = me.orbitRO.y + o.y * me.orbitRS.y;
		s.x *= me.orbitRS.x;
		s.y *= me.orbitRS.y;
	}
	float px = 1 / me.size.x, py = 1 / me.size.y;
	o.x -= 10 * px;
	o.y -= 8 * py;
	s.x += 20 * px;
	s.y += 16 * py;
	draw_Fill(o, s, '0.02 0.06 0.13', 0.62);
	draw_Fill(o, eX * s.x + eY * py, ORBIT_C_LINE, 0.45);
	draw_Fill(o + eY * (s.y - py), eX * s.x + eY * py, ORBIT_C_LINE, 0.18);
	draw_Fill(o, eX * px + eY * s.y, ORBIT_C_LINE, 0.18);
	draw_Fill(o + eX * (s.x - px), eX * px + eY * s.y, ORBIT_C_LINE, 0.18);
	draw_Fill(o, eX * (44 * px) + eY * (3 * py), ORBIT_C_ORANGE, 1);
}

void XonoticOrbitDialog_orbitDrawBody(entity me)
{
}

void XonoticOrbitDialog_orbitDrawHints(entity me)
{
	if (!me.orbitTabs)
		return;
	float hx = me.orbitW - 56 - 330;
	hx = Orbit_drawHint(me, hx, 857, "↑ ↓", _("SELECT"), 0);
	Orbit_drawHint(me, hx, 857, "← →", _("TABS"), 0);
}

void XonoticOrbitDialog_draw(entity me)
{
	float k = me.orbitScale;
	float sp = k / me.size.x; // 1 píxel de diseño, en horizontal
	vector fs, p, hs;

	if (!me.orbitFullscreen)
	{
		// placa compacta: antetítulo, título, línea naranja y texto
		float W = me.size.x / k, H = me.size.y / k;
		float B = 56, inset = B * 20 / 128;
		// atenúa lo de detrás: la pantalla de inicio o, en partida, el juego
		p = globalToBox(eX * -conwidth + eY * -conheight, draw_shift, draw_scale);
		hs = globalToBoxSize(eX * (3 * conwidth) + eY * (3 * conheight), draw_scale);
		draw_Fill(p, hs, '0.01 0.03 0.07', ((gamestatus & (GAME_ISSERVER | GAME_CONNECTED)) ? 0.8 : 0.55));
		draw_BorderPicture(Orbit_pos(me, -inset, -inset), strcat(ORBIT_GFX, "panel"), Orbit_size(me, W + 2 * inset, H + 2 * inset), '1 1 1', 1, Orbit_size(me, B, B));
		Orbit_drawBracket(me, -10, -10, 1, 1);
		Orbit_drawBracket(me, W + 10, H + 10, -1, -1);
		fs = Orbit_size(me, 13, 13);
		string kick = me.orbitKicker;
		if (kick == "" && me.orbitSection >= 0)
			kick = strcat("0", ftos(me.orbitSection + 1), "  //  ", Orbit_sectionKicker(me.orbitSection));
		if (kick != "")
			Orbit_drawSpaced(Orbit_pos(me, 32, 28), kick, fs, ORBIT_C_KICKER, 1, 4 * sp);
		draw_beginBoldFont();
		fs = Orbit_size(me, 28, 28);
		Orbit_drawSpaced(Orbit_pos(me, 31, 48), Orbit_frameHeading(me), fs, '1 1 1', 1, 3 * sp);
		draw_endBoldFont();
		Orbit_fillPx(me, 32, 88, 44, 3, ORBIT_C_ORANGE, 1);
		if (me.orbitText != "")
		{
			fs = Orbit_size(me, 17, 17);
			float y = 106;
			for (getWrappedLine_remaining = me.orbitText; getWrappedLine_remaining && y < me.orbitHeadH - 8; y += 24)
			{
				string ln = getWrappedLine(Orbit_size(me, W - 64, 0).x, fs, draw_TextWidth_WithColors);
				draw_Text(Orbit_pos(me, 32, y), ln, fs, ORBIT_C_TEXT, 1, true);
			}
			getWrappedLine_remaining = string_null;
		}
		SUPER(XonoticOrbitDialog).draw(me);
		return;
	}

	// en partida, un velo para que el juego no compita con el texto
	if (gamestatus & (GAME_ISSERVER | GAME_CONNECTED))
		draw_Fill('0 0 0', '1 1 0', '0.01 0.03 0.07', 0.72);

	// ---- cabecera
	fs = Orbit_size(me, 13, 13);
	string kick = _("HOME");
	if (me.orbitSection >= 0)
		kick = strcat(kick, "  /  0", ftos(me.orbitSection + 1), "  ·  ", Orbit_sectionKicker(me.orbitSection));
	Orbit_drawSpaced(Orbit_pos(me, 56, 44), kick, fs, ORBIT_C_KICKER, 1, 4 * sp);
	draw_beginBoldFont();
	fs = Orbit_size(me, 46, 46);
	Orbit_drawSpaced(Orbit_pos(me, 54, 64), Orbit_frameHeading(me), fs, '1 1 1', 1, 6 * sp);
	draw_endBoldFont();

	p = Orbit_pos(me, 0, 126);
	p.x = 0;
	hs = Orbit_size(me, 0, 6);
	hs.x = 1;
	draw_Picture(p, strcat(ORBIT_GFX, "hline"), hs, '1 1 1', 1);
	Orbit_fillPx(me, 56, 127, 150, 3, ORBIT_C_ORANGE, 1);

	// ---- regla lateral (como en la pantalla de inicio)
	for (int t = 0; t <= 27; ++t)
	{
		bool major = (t == 0 || t == 4 || t == 8 || t == 12 || t == 16 || t == 20 || t == 24);
		Orbit_fillPx(me, 24, 160 + t * 24, (major ? 14 : 8), 1, ORBIT_C_LINE, (major ? 0.45 : 0.3));
	}
	Orbit_fillPx(me, 24, 160, 1, 668, ORBIT_C_LINE, 0.18);

	// ---- pie
	p = Orbit_pos(me, 0, 828);
	p.x = 0;
	draw_Picture(p, strcat(ORBIT_GFX, "hline"), hs, '1 1 1', 0.7);

	me.orbitDrawBody(me);
	SUPER(XonoticOrbitDialog).draw(me);
	me.orbitDrawHints(me);
}

// teclas que nadie usó: pestañas con ← →, ↑ sube a las pestañas, ↓ entra en el contenido
float Orbit_frameKeys(entity me, float key)
{
	bool left = (key == K_LEFTARROW || key == K_KP_LEFTARROW);
	bool right = (key == K_RIGHTARROW || key == K_KP_RIGHTARROW);
	bool up = (key == K_UPARROW || key == K_KP_UPARROW);
	bool down = (key == K_DOWNARROW || key == K_KP_DOWNARROW);
	entity f = me.focusedChild;
	bool onTab = (f && f.orbitKind == ORBIT_TAB);
	entity top = Orbit_frameTop(me);
	entity box = (me.orbitTabs ? top : me);
	if (!onTab && box && (left || right || up || down))
		if (Orbit_navMove(me, box, (right ? 1 : (left ? -1 : 0)), (down ? 1 : (up ? -1 : 0))))
			return 1;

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
	if (up && !onTab && top && top.tabSelectingButton)
	{
		me.setFocus(me, top.tabSelectingButton);
		return 1;
	}
	if ((down || (!me.orbitFullscreen && (up || left || right))) && (onTab || !f || f == me.orbitBack))
	{
		entity e = NULL;
		if (!me.orbitFullscreen)
		{
			e = me.preferredFocusedGrandChild(me);
			if (e && !Orbit_navUsable(e))
				e = NULL;
		}
		if (!e)
			e = Orbit_firstFocusable(top ? top : me);
		if (e)
		{
			Orbit_focusPath(me, e);
			return 1;
		}
	}
	return 0;
}

float XonoticOrbitDialog_keyDown(entity me, float key, float ascii, float shift)
{
	if (SUPER(XonoticOrbitDialog).keyDown(me, key, ascii, shift))
		return 1;
	return Orbit_frameKeys(me, key);
}
