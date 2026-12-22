#include "orbit.qh"
#include "orbit_kern.qh"

#include "mainwindow.qh"
#include "leavematchbutton.qh"
#include "serverlist.qh"
#include "util.qh"
#include "../item/modalcontroller.qh"

// La composición se diseña sobre 1600x900 «píxeles de diseño» y se escala
// para que quepa en la pantalla (se centra si sobra espacio).
const float ORBIT_W = 1600;
const float ORBIT_H = 900;
// En pantallas más estrechas que 16:9 (16:10, 4:3, 5:4) el diseño no se encoge
// con franjas arriba y abajo: llena la altura y se estrecha hasta ORBIT_MINW
const float ORBIT_MINW = 1280;

// escala del diseño en un área de tamaño sz
float Orbit_fitScale(vector sz)
{
	return min(sz.y / ORBIT_H, sz.x / ORBIT_MINW);
}

// ancho del diseño en esa área, entre ORBIT_MINW y ORBIT_W (más ancho, se centra)
float Orbit_fitWidth(vector sz, float k)
{
	return bound(ORBIT_MINW, sz.x / k, ORBIT_W);
}

// paleta
const vector ORBIT_C_TEXT    = '0.81 0.90 1';
const vector ORBIT_C_SUB     = '0.56 0.70 0.84';
const vector ORBIT_C_SUB_F   = '0.85 0.93 1';
const vector ORBIT_C_NUM     = '0.44 0.61 0.79';
const vector ORBIT_C_NUM_F   = '1 0.70 0.42';
const vector ORBIT_C_ORANGE  = '1 0.54 0.16';
const vector ORBIT_C_KICKER  = '1 0.65 0.32';
const vector ORBIT_C_LABEL   = '0.56 0.73 0.90';
const vector ORBIT_C_DESC    = '0.72 0.83 0.93';
const vector ORBIT_C_CTA     = '1 0.96 0.93';
const vector ORBIT_C_CTA_SUB = '1 0.88 0.76';
const vector ORBIT_C_ROW     = '0.84 0.92 1';
const vector ORBIT_C_LINE    = '0.47 0.75 1';
const vector ORBIT_C_BRACKET = '0.35 0.72 1';
const vector ORBIT_C_NAME    = '1 0.82 0.54';
const vector ORBIT_C_GOOD    = '0.45 0.92 0.55'; // ping bueno, «en línea»
const vector ORBIT_C_FAIR    = '1 0.85 0.40';    // ping regular

// acciones de los botones del panel
const int ORBIT_ACT_NONE = 0;
const int ORBIT_ACT_OPEN = 1;
const int ORBIT_ACT_INSTANT = 2;
const int ORBIT_ACT_CMD = 3;
const int ORBIT_ACT_PLAYNOW = 4;

void InstantAction_LoadMap(entity btn, entity dummy);

entity orbit_nav[ORBIT_SECTIONS];

// destinos que abren los botones (se buscan una vez, al crear el menú)
entity orbit_t_campaign, orbit_t_create, orbit_t_guide, orbit_t_servers, orbit_t_profile;
entity orbit_t_demos, orbit_t_screenshots, orbit_t_music, orbit_t_settings, orbit_t_graphics;
entity orbit_t_input, orbit_t_audio, orbit_t_credits;

// ---------------------------------------------------------------- utilidades

entity Orbit_findClass(string cname)
{
	return find(NULL, classname, cname);
}

// abre el diálogo que contiene a «target» encima de la pantalla de inicio y,
// si «target» es una pestaña, la selecciona (también pestañas anidadas)
void Orbit_clickTabs(entity wnd, entity stop)
{
	if (wnd == stop || !wnd.parent)
		return;
	Orbit_clickTabs(wnd.parent, stop);
	if (wnd.parent.instanceOfModalController && wnd.tabSelectingButton)
		TabButton_Click(wnd.tabSelectingButton, wnd);
}

void Orbit_OpenTarget(entity btn, entity target)
{
	if (!target)
		return;
	entity dlg = target;
	while (dlg.parent && dlg.parent != main)
		dlg = dlg.parent;
	if (dlg.parent != main)
		return;
	if (dlg.ModalController_state != 1)
		DialogOpenButton_Click(btn, dlg);
	if (target != dlg)
		Orbit_clickTabs(target, dlg);
}

// show the section that belongs to a section dialog (e.g. Quit when F10 opens it)
void Orbit_selectSectionOf(entity home, entity dlg)
{
	for (int i = 0; i < ORBIT_SECTIONS; ++i)
		if (orbit_dialog[i] == dlg && home.section != i)
			home.selectSection(home, i);
}

// clicking a section opens its dialog; select the section right away, even if
// the pointer hasn't rested on it long enough for the hover to switch it
void Orbit_NavClick(entity btn, entity dlg)
{
	Orbit_selectSectionOf(btn.parent, dlg);
	// en partida, «Salir» muestra sus opciones (abandonar la partida o cerrar
	// Xonotic) en lugar de preguntar directamente si se quiere cerrar el juego
	if (dlg == orbit_dialog[5] && (gamestatus & (GAME_ISSERVER | GAME_CONNECTED)))
	{
		entity home = btn.parent;
		home.setFocus(home, home.cta);
		return;
	}
	DialogOpenButton_Click(btn, dlg);
}

void Orbit_RunCommand(entity btn, entity unused)
{
	localcmd("\n", btn.orbitCmd, "\n");
}

void Orbit_InstantAction(entity btn, entity unused)
{
	InstantAction_LoadMap(btn, NULL);
}

// ---------------------------------------------------------------- en línea
// Multijugador muestra cuánta gente juega ahora y los servidores con más
// jugadores; «Jugar ahora» entra al mejor de ellos o, si no hay nadie, empieza
// una partida contra bots. Los datos salen de la lista de servidores del motor
// (la misma del buscador): se pide al abrir el menú y cada minuto y medio
// mientras se ve la pantalla de inicio, y se repasa con filtros propios que
// después se devuelven a los del buscador. Se apaga con «menu_orbit_online 0».

const float ORBIT_ONLINE_REQUERY = 90; // segundos entre una petición de la lista y la siguiente
const float ORBIT_ONLINE_SETTLE = 7;   // segundos hasta que han respondido casi todos los servidores

entity orbit_slist;     // el buscador de servidores (XonoticServerList)
bool orbit_srvJoinable; // lo deja Orbit_serverMode: el servidor acepta jugadores nuevos

bool Orbit_inMatch()
{
	return boolean(gamestatus & (GAME_ISSERVER | GAME_CONNECTED));
}

bool Orbit_onlineOn()
{
	return cvar("menu_orbit_online") != 0;
}

// el panel de Multijugador con «Jugar ahora» (fuera de partida)
bool Orbit_hubWanted(entity me)
{
	return me.section == 1 && !Orbit_inMatch() && Orbit_onlineOn();
}

bool Orbit_onlineSettled(entity me)
{
	return me.onlineQueryTime >= 0 && time >= me.onlineQueryTime + ORBIT_ONLINE_SETTLE;
}

// modo de juego del servidor i de la lista ("ctf", "dm"...), según su qcstatus;
// deja en orbit_srvJoinable si acepta jugadores nuevos (lo mismo que mira el buscador)
string Orbit_serverMode(int i)
{
	int m = tokenizebyseparator(gethostcachestring(SLIST_FIELD_QCSTATUS, i), ":");
	orbit_srvJoinable = true;
	if (m < 2)
		return "";
	string mode = argv(0);
	for (int j = 2; j < m; ++j)
	{
		string a = argv(j);
		if (a == "")
			break;
		if (substring(a, 0, 1) == "S" && stof(substring(a, 1, -1)) == 0)
			orbit_srvJoinable = false; // solo se puede entrar como espectador
	}
	return mode;
}

// pesa más la gente que el ping, pero un servidor lejano tiene que estar más lleno para ganar
float Orbit_serverScore(float humans, float ping)
{
	return humans - max(0, ping - 100) / 25 - max(0, ping - 180) / 10 - ping / 10000;
}

entity Orbit_serverRow(entity me, int i)
{
	switch (i)
	{
		case 0: return me.srv0;
		case 1: return me.srv1;
	}
	return me.srv2;
}

// copia los datos del servidor i de la lista en la fila b (i < 0: fila vacía)
void Orbit_setServerRow(entity b, int i)
{
	if (i < 0)
	{
		strfree(b.srvAddr);
		return;
	}
	string mode = strtoupper(Orbit_serverMode(i));
	string map = gethostcachestring(SLIST_FIELD_MAP, i);
	strcpy(b.srvAddr, gethostcachestring(SLIST_FIELD_CNAME, i));
	strcpy(b.srvName, gethostcachestring(SLIST_FIELD_NAME, i));
	strcpy(b.srvInfo, ((mode != "") ? strcat(mode, "  \xC2\xB7  ", map) : map));
	b.srvHumans = gethostcachenumber(SLIST_FIELD_NUMHUMANS, i);
	b.srvMax = gethostcachenumber(SLIST_FIELD_MAXPLAYERS, i);
	b.srvPing = gethostcachenumber(SLIST_FIELD_PING, i);
}

// solo se ven (y se pueden elegir) las filas que tienen servidor
void Orbit_showServerRows(entity me)
{
	for (int i = 0; i < 3; ++i)
	{
		entity b = Orbit_serverRow(me, i);
		b.orbitHidden = !(me.hubLayout && b.srvAddr != "");
		b.disabled = b.orbitHidden;
		b.focusable = !b.orbitHidden;
		if (b.orbitHidden && me.focusedChild == b)
			me.setFocus(me, (me.hubLayout ? me.cta : NULL));
	}
}

void Orbit_onlineQuery(entity me)
{
	me.onlineQueryTime = time;
	if (orbit_slist && orbit_slist.currentSortField != -1)
	{
		// el buscador pide la lista con sus filtros y así no la vuelve a pedir enseguida
		orbit_slist.nextRefreshTime = time + 10;
		orbit_slist.refreshServerList(orbit_slist, REFRESHSERVERLIST_ASK);
	}
	else
		refreshhostcache(false); // el buscador aún no se ha abierto (al abrirlo pide la suya)
}

// clave de un servidor, para reconocerlo aunque se anuncie con dos direcciones (IPv4 e IPv6);
// no usa el mapa, porque al cambiarlo una dirección puede contestar con el nuevo y la otra con el viejo
string Orbit_serverKey(int i)
{
	string a = gethostcachestring(SLIST_FIELD_CNAME, i);
	int colon = -1;
	for (int o = strstrofs(a, ":", 0); o >= 0; o = strstrofs(a, ":", o + 1))
		colon = o;
	return strcat(strdecolorize(gethostcachestring(SLIST_FIELD_NAME, i)), "\x01",
		substring(a, colon + 1, -1), "\x01", ftos(gethostcachenumber(SLIST_FIELD_MAXPLAYERS, i)));
}

// el servidor con más gente (pesando el ping) en el que se puede jugar, sin contar
// los de las claves skipA y skipB; matchOnly: solo modos de partida normales
int Orbit_pickServer(float maxping, bool matchOnly, string skipA, string skipB)
{
	int count = gethostcachevalue(SLIST_HOSTCACHEVIEWCOUNT);
	int best = -1;
	float bestScore = 0;
	for (int i = 0; i < count; ++i)
	{
		int h = gethostcachenumber(SLIST_FIELD_NUMHUMANS, i);
		float ping = gethostcachenumber(SLIST_FIELD_PING, i);
		if (h <= 0 || gethostcachenumber(SLIST_FIELD_FREESLOTS, i) <= 0 || ping <= 0 || ping > maxping)
			continue;
		float sc = Orbit_serverScore(h, ping);
		if (best >= 0 && sc <= bestScore)
			continue;
		string mode = Orbit_serverMode(i);
		if (!orbit_srvJoinable)
			continue;
		// «Jugar ahora» busca una partida, no una carrera contra el reloj ni un cooperativo
		if (matchOnly && (mode == "cts" || mode == "race" || mode == "coop"))
			continue;
		if (skipA != "")
		{
			string key = Orbit_serverKey(i);
			if (key == skipA || key == skipB)
				continue;
		}
		best = i;
		bestScore = sc;
	}
	return best;
}

// repasa las respuestas: total de jugadores, los tres mejores servidores y el de «Jugar ahora»
void Orbit_onlineScan(entity me)
{
	me.onlineScanTime = time;

	// vista propia de la lista: todos los servidores menos los vetados, los más llenos primero
	resethostcachemasks();
	int m = SLIST_MASK_AND - 1;
	int n = tokenizebyseparator(_Nex_ExtResponseSystem_BannedServers, " ");
	for (int i = 0; i < n; ++i)
		if (argv(i) != "")
			sethostcachemaskstring(++m, SLIST_FIELD_CNAME, argv(i), SLIST_TEST_NOTSTARTSWITH);
	sethostcachesort(SLIST_FIELD_NUMHUMANS, SLSF_DESCENDING);
	resorthostcache();

	// jugadores en total, contando una sola vez cada servidor
	int count = gethostcachevalue(SLIST_HOSTCACHEVIEWCOUNT);
	int humans = 0, servers = 0;
	string seen = "\x02";
	for (int i = 0; i < count; ++i)
	{
		int h = gethostcachenumber(SLIST_FIELD_NUMHUMANS, i);
		if (h <= 0)
			continue;
		string key = strcat(Orbit_serverKey(i), "\x02");
		if (strstrofs(seen, strcat("\x02", key), 0) >= 0)
			continue;
		seen = strcat(seen, key);
		humans += h;
		++servers;
	}
	me.onlineHumans = humans;
	me.onlineServers = servers;
	me.onlineReplies = count;

	float maxping = ((autocvar_menu_slist_maxping > 0) ? autocvar_menu_slist_maxping : 300);
	int best = Orbit_pickServer(maxping, true, "", "");
	if (best >= 0)
	{
		strcpy(me.onlineBest, gethostcachestring(SLIST_FIELD_CNAME, best));
		strcpy(me.onlineBestName, strdecolorize(gethostcachestring(SLIST_FIELD_NAME, best)));
		me.onlineBestHumans = gethostcachenumber(SLIST_FIELD_NUMHUMANS, best);
		me.onlineBestPing = gethostcachenumber(SLIST_FIELD_PING, best);
	}
	else
	{
		strfree(me.onlineBest);
		strfree(me.onlineBestName);
	}

	// las filas no cambian mientras el jugador tiene una seleccionada
	entity f = me.focusedChild;
	if (!(f && f.orbitKind == ORBIT_SERVER))
	{
		int top0 = Orbit_pickServer(maxping, false, "", "");
		string k0 = ((top0 >= 0) ? Orbit_serverKey(top0) : "");
		int top1 = ((top0 >= 0) ? Orbit_pickServer(maxping, false, k0, k0) : -1);
		string k1 = ((top1 >= 0) ? Orbit_serverKey(top1) : "");
		int top2 = ((top1 >= 0) ? Orbit_pickServer(maxping, false, k0, k1) : -1);
		Orbit_setServerRow(me.srv0, top0);
		Orbit_setServerRow(me.srv1, top1);
		Orbit_setServerRow(me.srv2, top2);
	}
	Orbit_showServerRows(me);

	// el buscador recupera sus filtros y su orden
	if (orbit_slist && orbit_slist.currentSortField != -1)
		orbit_slist.refreshServerList(orbit_slist, REFRESHSERVERLIST_REFILTER);
}

void Orbit_joinServer(string addr)
{
	// las pruebas automáticas (scripts/run-game.sh) nunca entran a servidores de verdad
	if (cvar("menu_orbit_dryrun"))
	{
		LOG_INFOF("Orbit: prueba, no me conecto a %s", addr);
		return;
	}
	localcmd(sprintf("connect %s\n", addr));
}

// lo que hará «Jugar ahora»: la dirección del servidor, o "" para jugar contra bots
string Orbit_playNowChoice(entity me)
{
	return me.onlineBest;
}

void Orbit_playNowGo(entity me)
{
	me.playNowPending = 0;
	string addr = Orbit_playNowChoice(me);
	if (addr != "")
		Orbit_joinServer(addr);
	else
		InstantAction_LoadMap(me.cta, NULL); // nadie con quien jugar: una partida contra bots
}

void Orbit_PlayNow(entity btn, entity unused)
{
	entity me = btn.orbitHome;
	if (me.playNowPending)
	{
		me.playNowPending = 0; // otro clic cancela la búsqueda
		return;
	}
	if (me.onlineQueryTime < 0 || time > me.onlineQueryTime + ORBIT_ONLINE_REQUERY)
		Orbit_onlineQuery(me);
	if (Orbit_onlineSettled(me))
		Orbit_playNowGo(me);
	else
		me.playNowPending = me.onlineQueryTime + ORBIT_ONLINE_SETTLE; // decide cuando hayan respondido
}

void Orbit_JoinRow(entity btn, entity unused)
{
	if (btn.srvAddr != "")
		Orbit_joinServer(btn.srvAddr);
}

// cada cuadro de la pantalla de inicio: pide la lista, repasa las respuestas y resuelve «Jugar ahora»
void Orbit_onlineFrame(entity me)
{
	bool active = (me.ModalController_state == 1);
	if (me.playNowPending && (!active || !me.hubLayout))
		me.playNowPending = 0; // el jugador se fue a otra parte
	if (!active || Orbit_inMatch() || !Orbit_onlineOn())
		return;
	if (me.onlineQueryTime < 0 || time > me.onlineQueryTime + ORBIT_ONLINE_REQUERY)
		Orbit_onlineQuery(me);
	// mientras llegan respuestas se repasa cada segundo; después, cada pocos
	float every = ((time < me.onlineQueryTime + ORBIT_ONLINE_SETTLE + 8) ? 1 : 4);
	if (me.onlineScanTime < 0 || time >= me.onlineScanTime + every)
		Orbit_onlineScan(me);
	if (me.playNowPending && time >= me.playNowPending)
	{
		Orbit_onlineScan(me);
		Orbit_playNowGo(me);
	}
}

// subtítulo de «Jugar ahora»: a qué partida entraría
string Orbit_playNowSubtitle(entity me, float maxw, vector fs)
{
	if (me.playNowPending)
		return strcat(_("Finding a match"), substring("...", 0, 1 + floor(time * 3) % 3));
	if (me.onlineBest != "")
	{
		string pre = ((me.onlineBestHumans == 1) ? _("1 player on") : sprintf(_("%d players on"), me.onlineBestHumans));
		string post = sprintf("  \xC2\xB7  %d ms", me.onlineBestPing);
		float room = maxw - draw_TextWidth(strcat(pre, " ", post), false, fs);
		return strcat(pre, " ", draw_TextShortenToWidth(me.onlineBestName, room, false, fs), post);
	}
	if (Orbit_onlineSettled(me))
		return _("Nobody is playing online right now: a match against bots");
	return _("Finds the busiest match near you");
}

// subtítulo de la sección Multijugador: cuánta gente juega ahora
string Orbit_onlineNavText(entity home)
{
	if (Orbit_inMatch() || !Orbit_onlineOn() || home.onlineHumans <= 0)
		return "";
	if (home.onlineHumans == 1)
		return _("1 player online now");
	return sprintf(_("%d players online now"), home.onlineHumans);
}

// texto con espaciado entre letras; devuelve el ancho dibujado
// letra sin tilde, para buscar su par en ORBIT_KERN («Ó» se ajusta como «O»)
string Orbit_kernBase(string c)
{
	if (strstrofs("ÁÀÂÄ", c, 0) >= 0) return "A";
	if (strstrofs("ÉÈÊË", c, 0) >= 0) return "E";
	if (strstrofs("ÍÌÎÏ", c, 0) >= 0) return "I";
	if (strstrofs("ÓÒÔÖ", c, 0) >= 0) return "O";
	if (strstrofs("ÚÙÛÜ", c, 0) >= 0) return "U";
	if (c == "Ñ") return "N";
	return c;
}

// ajuste entre las letras a y b en fracciones del tamaño de la letra; el
// motor no aplica al menú el de la fuente (tabla en orbit_kern.qh)
float Orbit_kern(string a, string b)
{
	int i = strstrofs(ORBIT_KERN, strcat(" ", Orbit_kernBase(a), Orbit_kernBase(b)), 0);
	return ((i < 0) ? 0 : stof(substring(ORBIT_KERN, i + 3, 4)) / 1000);
}

// avance de la letra i: su ancho más el ajuste con la siguiente. Sin él, al
// dibujar letra a letra con espacio extra, pares como «LT» o «AV» dejan un hueco
float Orbit_charAdvance(string s, int i, int n, vector fs)
{
	string c = substring(s, i, 1);
	float w = draw_TextWidth(c, false, fs);
	if (i + 1 < n)
		w += Orbit_kern(c, substring(s, i + 1, 1)) * fs.x;
	return w;
}

float Orbit_spacedWidth(string s, vector fs, float spacing)
{
	float w = 0;
	int n = strlen(s);
	for (int i = 0; i < n; ++i)
		w += Orbit_charAdvance(s, i, n, fs) + spacing;
	return (n > 0) ? w - spacing : 0;
}

float Orbit_drawSpaced(vector o, string s, vector fs, vector col, float a, float spacing)
{
	float x0 = o.x;
	int n = strlen(s);
	for (int i = 0; i < n; ++i)
	{
		draw_Text(o, substring(s, i, 1), fs, col, a, false);
		o.x += Orbit_charAdvance(s, i, n, fs) + spacing;
	}
	return o.x - x0;
}

// placa de 3 tramos cuya textura lleva un margen transparente para el brillo:
// la parte visible ocupa todo el botón y el margen queda por fuera
void Orbit_drawPlate(entity me, string pic, float padFrac, float a)
{
	float th = me.size.y / (1 - 2 * padFrac);
	float pad = th * padFrac;
	vector o = eX * (-pad / me.size.x) + eY * (-pad / me.size.y);
	vector sz = eX * (1 + 2 * pad / me.size.x) + eY * (1 + 2 * pad / me.size.y);
	draw_ButtonPicture(o, pic, sz, '1 1 1', a);
}

// ---------------------------------------------------------------- botones

void XonoticOrbitButton_showNotify(entity me)
{
	me.focusable = (!me.disabled && !me.orbitHidden);
}

void XonoticOrbitButton_playClickSound(entity me)
{
	if (me.onClick == Orbit_NavClick || me.onClick == Orbit_OpenTarget)
		m_play_click_sound(MENU_SOUND_OPEN);
	else if (me.onClick == Orbit_frameBack_Click)
		m_play_click_sound(MENU_SOUND_CLOSE);
	else
		m_play_click_sound(MENU_SOUND_EXECUTE);
}

// retícula de foco: esquinas en L justo fuera del control (en coordenadas del control)
void Orbit_drawFocusCorners(vector px, vector col, float a)
{
	float d = 6, L = 11, T = 2;
	vector o = '0 0 0', sz = '0 0 0';
	for (int i = 0; i < 4; ++i)
	{
		bool r = ((i & 1) != 0), b = ((i & 2) != 0);
		float cx = (r ? 1 + d * px.x : -d * px.x);
		float cy = (b ? 1 + d * px.y : -d * px.y);
		o.x = (r ? cx - L * px.x : cx);
		o.y = (b ? cy - T * px.y : cy);
		sz.x = L * px.x;
		sz.y = T * px.y;
		draw_Fill(o, sz, col, a);
		o.x = (r ? cx - T * px.x : cx);
		o.y = (b ? cy - L * px.y : cy);
		sz.x = T * px.x;
		sz.y = L * px.y;
		draw_Fill(o, sz, col, a);
	}
}

// texto que cabe en «room» (coordenadas del elemento): la letra se encoge hasta
// 3/4 de su tamaño y, si aun así no cabe, el texto se recorta con «...»
vector orbit_fitFS;
string Orbit_fitText(string s, vector fs, float room, bool colors)
{
	float tw = draw_TextWidth(s, colors, fs);
	if (tw > room && tw > 0)
		fs *= max(0.75, room / tw);
	orbit_fitFS = fs;
	return draw_TextShortenToWidth(s, room, colors, fs);
}

void XonoticOrbitButton_draw(entity me)
{
	entity home = me.orbitHome;
	float k = home.orbitScale;
	vector px = eX * (k / me.size.x) + eY * (k / me.size.y); // 1 px de diseño en coordenadas del botón
	vector p = '0 0 0', fs = '0 0 0';
	string st;
	bool hot;

	me.focusable = (!me.disabled && !me.orbitHidden);

	float save = draw_alpha;
	if (me.disabled)
		draw_alpha *= me.disabledAlpha;

	bool isPressed = (me.forcePressed || me.pressed || me.clickTime > 0);
	hot = me.focused;
	if ((me.orbitKind == ORBIT_NAV || me.orbitKind == ORBIT_SMALL) && home.section == me.orbitIndex)
		hot = true;
	if (me.disabled)
		st = "_d";
	else if (isPressed)
		st = "_c";
	else if (hot)
		st = "_f";
	else
		st = "_n";

	switch (me.orbitKind)
	{
		case ORBIT_NAV:
			Orbit_drawPlate(me, strcat(ORBIT_GFX, "nav", st), 12 / 128, 1);
			fs = px * 15;
			p = px * 24; p.y = 20 * px.y;
			draw_Text(p, me.orbitNumber, fs, ((hot || isPressed) ? ORBIT_C_NUM_F : ORBIT_C_NUM), 1, false);
			draw_beginBoldFont();
			fs = px * 27;
			p.x = 66 * px.x; p.y = 14 * px.y;
			Orbit_drawSpaced(p, me.orbitTitle, fs, ((hot || isPressed) ? '1 1 1' : ORBIT_C_TEXT), 1, 3 * px.x);
			draw_endBoldFont();
			fs = px * 15;
			p.y = 52 * px.y;
			string live = ((me.orbitIndex == 1) ? Orbit_onlineNavText(home) : "");
			if (live != "")
			{
				// punto verde que late: hay gente jugando ahora
				draw_Fill(eX * p.x + eY * (p.y + 4 * px.y), px * 7, ORBIT_C_GOOD, 0.6 + 0.4 * sin(time * 4));
				p.x += 15 * px.x;
				live = Orbit_fitText(live, fs, 1 - p.x - 18 * px.x, false);
				draw_Text(p, live, orbit_fitFS, ((hot || isPressed) ? ORBIT_C_SUB_F : ORBIT_C_GOOD), 1, false);
			}
			else
			{
				string ns = Orbit_fitText(me.orbitSubtitle, fs, 1 - p.x - 18 * px.x, false);
				draw_Text(p, ns, orbit_fitFS, ((hot || isPressed) ? ORBIT_C_SUB_F : ORBIT_C_SUB), 1, false);
			}
			break;
		case ORBIT_SMALL:
			Orbit_drawPlate(me, strcat(ORBIT_GFX, "nav", st), 12 / 128, 1);
			fs = px * 15;
			p.x = 22 * px.x; p.y = 0.5 - 0.5 * fs.y;
			draw_Text(p, me.orbitNumber, fs, ((hot || isPressed) ? ORBIT_C_NUM_F : ORBIT_C_NUM), 1, false);
			draw_beginBoldFont();
			fs = px * 18;
			p.x = 60 * px.x; p.y = 0.5 - 0.5 * fs.y;
			Orbit_drawSpaced(p, me.orbitTitle, fs, ((hot || isPressed) ? '1 1 1' : ORBIT_C_TEXT), 1, 2 * px.x);
			draw_endBoldFont();
			break;
		case ORBIT_CTA:
			Orbit_drawPlate(me, strcat(ORBIT_GFX, "cta", st), 12 / 128, 1);
			draw_beginBoldFont();
			fs = px * 30;
			p.x = 40 * px.x; p.y = 20 * px.y;
			Orbit_drawSpaced(p, me.orbitTitle, fs, ORBIT_C_CTA, 1, 3 * px.x);
			draw_endBoldFont();
			fs = px * 16;
			p.y = 62 * px.y;
			string sub = me.orbitSubtitle;
			if (me.onClick == Orbit_PlayNow)
				sub = Orbit_playNowSubtitle(home, 1 - 2 * p.x, fs);
			sub = Orbit_fitText(sub, fs, 1 - 2 * p.x, false);
			draw_Text(p, sub, orbit_fitFS, ORBIT_C_CTA_SUB, 1, false);
			break;
		case ORBIT_ROW:
			Orbit_drawPlate(me, strcat(ORBIT_GFX, "row", st), 4 / 128, 1);
			// en filas estrechas (las tres de Multijugador en 4:3) el texto va más pegado al borde
			p.x = ((me.size.x / k < 240) ? 16 : 28) * px.x;
			string rt = Orbit_fitText(me.orbitTitle, px * 18, 1 - p.x - 14 * px.x, false);
			fs = orbit_fitFS;
			p.y = 0.5 - 0.5 * fs.y;
			draw_Text(p, rt, fs, ((hot || isPressed) ? '1 1 1' : ORBIT_C_ROW), 1, false);
			break;
		case ORBIT_TAB:
			Orbit_drawPlate(me, strcat(ORBIT_GFX, "tab", st), 4 / 64, 1);
			if (me.focused && !me.disabled)
				Orbit_drawFocusCorners(px, ORBIT_C_ORANGE, 1);
			draw_beginBoldFont();
			fs = px * 17;
			string tt = strtoupper(me.orbitTitle);
			p.x = 0.5 - 0.5 * Orbit_spacedWidth(tt, fs, 2 * px.x);
			p.y = 0.5 - 0.5 * fs.y;
			Orbit_drawSpaced(p, tt, fs, ((hot || isPressed) ? '1 1 1' : ORBIT_C_TEXT), 1, 2 * px.x);
			draw_endBoldFont();
			break;
		case ORBIT_SERVER:
		{
			Orbit_drawPlate(me, strcat(ORBIT_GFX, "row", st), 4 / 128, 1);
			bool lit = (hot || isPressed);
			// ping a la derecha, con color según lo bueno que es
			fs = px * 15;
			string ps = sprintf("%d ms", me.srvPing);
			vector pc = ((me.srvPing <= 80) ? ORBIT_C_GOOD : ((me.srvPing <= 150) ? ORBIT_C_FAIR : ORBIT_C_ORANGE));
			p.x = 1 - 24 * px.x - draw_TextWidth(ps, false, fs);
			p.y = 0.5 - 0.5 * fs.y;
			draw_Text(p, ps, fs, pc, 1, false);
			// jugadores: «12» grande y «/16» pequeño, alineados a la derecha
			float rx = 1 - 112 * px.x;
			vector fm = px * 14;
			string ms = sprintf("/%d", me.srvMax);
			float mw = draw_TextWidth(ms, false, fm);
			draw_beginBoldFont();
			fs = px * 21;
			string hs = ftos(me.srvHumans);
			float hw = draw_TextWidth(hs, false, fs);
			p.x = rx - mw - hw;
			p.y = 0.5 - 0.5 * fs.y;
			draw_Text(p, hs, fs, (lit ? '1 1 1' : ORBIT_C_TEXT), 1, false);
			draw_endBoldFont();
			p.x = rx - mw;
			p.y = 0.5 - 0.5 * fs.y + 0.62 * (fs.y - fm.y);
			draw_Text(p, ms, fm, ORBIT_C_SUB, 1, false);
			// nombre del servidor y, debajo, modo y mapa
			float nx = 24 * px.x;
			float nw = rx - mw - hw - 28 * px.x - nx;
			fs = px * 17;
			p.x = nx;
			p.y = 8 * px.y;
			draw_Text(p, draw_TextShortenToWidth(me.srvName, nw, true, fs), fs, (lit ? '1 1 1' : ORBIT_C_ROW), 1, true);
			fs = px * 13;
			p.y = 31 * px.y;
			draw_Text(p, draw_TextShortenToWidth(me.srvInfo, nw, false, fs), fs, (lit ? ORBIT_C_SUB_F : ORBIT_C_SUB), 1, false);
			break;
		}
		case ORBIT_KEY:
		{
			bool lit = (hot || isPressed);
			fs = px * 14;
			float kw = draw_TextWidth(me.orbitNumber, false, fs) + 16 * px.x;
			draw_Fill(eY * (0.5 - 13 * px.y), eX * kw + eY * (22 * px.y), (lit ? ORBIT_C_ORANGE : ORBIT_C_LINE), (lit ? 0.4 : 0.2));
			draw_Fill(eY * (0.5 + 8 * px.y), eX * kw + eY * px.y, (lit ? ORBIT_C_ORANGE : ORBIT_C_LINE), (lit ? 1 : 0.45));
			p.x = 8 * px.x; p.y = 0.5 - 9 * px.y;
			draw_Text(p, me.orbitNumber, fs, '0.93 0.97 1', 1, false);
			p.x = kw + 10 * px.x;
			Orbit_drawSpaced(p, me.orbitTitle, fs, (lit ? ORBIT_C_CTA : ORBIT_C_LABEL), 1, 2 * px.x);
			break;
		}
		case ORBIT_CHIP:
			Orbit_drawPlate(me, strcat(ORBIT_GFX, "chip", (st == "_d") ? "_n" : st), 4 / 128, 1);
			fs = px * 17;
			p.x = 80 * px.x; p.y = 12 * px.y;
			string nm = cvar_string("_cl_name");
			nm = draw_TextShortenToWidth(nm, 1 - p.x - 14 * px.x, true, fs);
			draw_Text(p, nm, fs, ORBIT_C_NAME, 1, true);
			fs = px * 13;
			p.y = 38 * px.y;
			Orbit_drawSpaced(p, _("VIEW PROFILE"), fs, (hot ? ORBIT_C_SUB_F : ORBIT_C_LABEL), 1, 2 * px.x);
			break;
	}

	draw_alpha = save;

	// pulsación con teclado: se ejecuta con un pequeño retraso (igual que Button)
	if (me.clickTime > 0 && me.clickTime <= frametime)
	{
		if (!me.disabled && me.onClick)
			me.onClick(me, me.onClickEntity);
	}
	me.clickTime -= frametime;
}

entity Orbit_makeButton(entity home, int kind, int idx)
{
	entity b = NEW(XonoticOrbitButton);
	b.orbitKind = kind;
	b.orbitIndex = idx;
	b.orbitHome = home;
	b.srcMulti = 1;
	return b;
}

void Orbit_setAction(entity home, entity b, string title, string sub, int act, entity target, string cmd)
{
	b.orbitTitle = title;
	b.orbitSubtitle = sub;
	b.orbitCmd = cmd;
	b.onClickEntity = target;
	b.forcePressed = false;
	switch (act)
	{
		case ORBIT_ACT_OPEN: b.onClick = Orbit_OpenTarget; break;
		case ORBIT_ACT_INSTANT: b.onClick = Orbit_InstantAction; break;
		case ORBIT_ACT_CMD: b.onClick = Orbit_RunCommand; break;
		case ORBIT_ACT_PLAYNOW: b.onClick = Orbit_PlayNow; break;
		default: b.onClick = func_null; break;
	}
	b.orbitHidden = (act == ORBIT_ACT_NONE || (act == ORBIT_ACT_OPEN && !target));
	b.disabled = b.orbitHidden;
	b.focusable = !b.orbitHidden;
	if (b.orbitHidden && home.focusedChild == b)
		home.setFocus(home, NULL);
}

// ---------------------------------------------------------------- secciones

string Orbit_sectionKicker(int s)
{
	switch (s)
	{
		case 0: return _("OFFLINE");
		case 1: return _("ONLINE");
		case 2: return _("REPLAYS");
		case 3: return _("SYSTEM");
		case 4: return _("TEAM");
		default: return _("SESSION");
	}
}

string Orbit_sectionDescription(int s, bool hub)
{
	if (hub)
		return _("Jump into the busiest match near you, or pick a server.");
	switch (s)
	{
		case 0: return _("Warm up against bots in a random match, play through the campaign or set up your own game with any map and rules.");
		case 1: return _("Find a server and fight players from all over the world, or host your own match to play with friends.");
		case 2: return _("Watch recorded matches, browse your screenshots and listen to the Xonotic soundtrack.");
		case 3: return _("Tune graphics, controls, audio and gameplay. Most changes apply right away.");
		case 4: return _("Xonotic is a free and open-source game, made by volunteers since 2010.");
		default:
			if (gamestatus & (GAME_ISSERVER | GAME_CONNECTED))
				return _("Leave the match to go back to the main menu, or close Xonotic. Your settings are saved automatically.");
			return _("Your settings are saved automatically when you quit.");
	}
}

void XonoticOrbitHome_selectSection(entity me, int s)
{
	me.section = s;
	me.sectionTime = time;
	bool hub = Orbit_hubWanted(me);
	switch (s)
	{
		case 0:
			Orbit_setAction(me, me.cta, _("INSTANT ACTION"), _("Random map and game mode, against bots"), ORBIT_ACT_INSTANT, NULL, "");
			Orbit_setAction(me, me.row0, _("Campaign"), "", ORBIT_ACT_OPEN, orbit_t_campaign, "");
			Orbit_setAction(me, me.row1, _("Custom match"), "", ORBIT_ACT_OPEN, orbit_t_create, "");
			Orbit_setAction(me, me.row2, _("Game guide"), "", ORBIT_ACT_OPEN, orbit_t_guide, "");
			break;
		case 1:
			if (hub)
			{
				// «Jugar ahora», los servidores con más gente y, abajo, el resto
				Orbit_setAction(me, me.cta, _("PLAY NOW"), "", ORBIT_ACT_PLAYNOW, NULL, "");
				Orbit_setAction(me, me.row0, _("All servers"), "", ORBIT_ACT_OPEN, orbit_t_servers, "");
				Orbit_setAction(me, me.row1, _("Create a match"), "", ORBIT_ACT_OPEN, orbit_t_create, "");
				Orbit_setAction(me, me.row2, _("Player profile"), "", ORBIT_ACT_OPEN, orbit_t_profile, "");
				break;
			}
			Orbit_setAction(me, me.cta, _("FIND A SERVER"), _("Browse online servers and join a match"), ORBIT_ACT_OPEN, orbit_t_servers, "");
			Orbit_setAction(me, me.row0, _("Create a match"), "", ORBIT_ACT_OPEN, orbit_t_create, "");
			Orbit_setAction(me, me.row1, _("Player profile"), "", ORBIT_ACT_OPEN, orbit_t_profile, "");
			Orbit_setAction(me, me.row2, "", "", ORBIT_ACT_NONE, NULL, "");
			break;
		case 2:
			Orbit_setAction(me, me.cta, _("WATCH DEMOS"), _("Replays of recorded matches"), ORBIT_ACT_OPEN, orbit_t_demos, "");
			Orbit_setAction(me, me.row0, _("Screenshots"), "", ORBIT_ACT_OPEN, orbit_t_screenshots, "");
			Orbit_setAction(me, me.row1, _("Music player"), "", ORBIT_ACT_OPEN, orbit_t_music, "");
			Orbit_setAction(me, me.row2, _("Game guide"), "", ORBIT_ACT_OPEN, orbit_t_guide, "");
			break;
		case 3:
			Orbit_setAction(me, me.cta, _("ALL SETTINGS"), _("Every option, sorted by topic"), ORBIT_ACT_OPEN, orbit_t_settings, "");
			Orbit_setAction(me, me.row0, _("Graphics"), "", ORBIT_ACT_OPEN, orbit_t_graphics, "");
			Orbit_setAction(me, me.row1, _("Keyboard and mouse"), "", ORBIT_ACT_OPEN, orbit_t_input, "");
			Orbit_setAction(me, me.row2, _("Audio"), "", ORBIT_ACT_OPEN, orbit_t_audio, "");
			break;
		case 4:
			Orbit_setAction(me, me.cta, _("VIEW CREDITS"), _("Developers, artists and contributors"), ORBIT_ACT_OPEN, orbit_t_credits, "");
			Orbit_setAction(me, me.row0, "", "", ORBIT_ACT_NONE, NULL, "");
			Orbit_setAction(me, me.row1, "", "", ORBIT_ACT_NONE, NULL, "");
			Orbit_setAction(me, me.row2, "", "", ORBIT_ACT_NONE, NULL, "");
			break;
		default:
			me.leaveVisible = boolean(gamestatus & (GAME_ISSERVER | GAME_CONNECTED));
			if (me.leaveVisible)
			{
				// en partida lo normal es abandonarla; cerrar Xonotic pide confirmación
				Orbit_setAction(me, me.cta, _("LEAVE THE MATCH"), _("Back to the main menu, Xonotic stays open"), ORBIT_ACT_CMD, NULL, LEAVEMATCH_CMD);
				Orbit_setAction(me, me.row0, _("Quit Xonotic"), "", ORBIT_ACT_OPEN, orbit_dialog[5], "");
			}
			else
			{
				Orbit_setAction(me, me.cta, _("QUIT GAME"), _("Close Xonotic now"), ORBIT_ACT_CMD, NULL, "quit");
				Orbit_setAction(me, me.row0, "", "", ORBIT_ACT_NONE, NULL, "");
			}
			Orbit_setAction(me, me.row1, "", "", ORBIT_ACT_NONE, NULL, "");
			Orbit_setAction(me, me.row2, "", "", ORBIT_ACT_NONE, NULL, "");
			break;
	}
	if (!hub)
		me.playNowPending = 0;
	if (hub != me.hubLayout)
	{
		// el panel de Multijugador acomoda sus botones de otra forma; se hace al
		// empezar a dibujar la pantalla, no aquí (esto puede ocurrir a mitad del
		// dibujo de un botón, al pulsarlo con el teclado)
		me.hubLayout = hub;
		me.orbitRelayout = true;
	}
	Orbit_showServerRows(me);
}

// ---------------------------------------------------------------- distribución

vector Orbit_pos(entity me, float x, float y)
{
	vector v;
	v.x = (me.orbitOrigin.x + x * me.orbitScale) / me.size.x;
	v.y = (me.orbitOrigin.y + y * me.orbitScale) / me.size.y;
	v.z = 0;
	return v;
}

vector Orbit_size(entity me, float w, float h)
{
	vector v;
	v.x = w * me.orbitScale / me.size.x;
	v.y = h * me.orbitScale / me.size.y;
	v.z = 0;
	return v;
}

void Orbit_place(entity me, entity e, float x, float y, float w, float h)
{
	e.Container_origin = Orbit_pos(me, x, y);
	e.Container_size = Orbit_size(me, w, h);
}

// panel derecho
// medidas del inicio: con el ancho de 16:9 la columna de secciones mide 560 y
// el panel 864; en pantallas más estrechas las dos se estrechan
float orbit_homeW, orbit_navW, orbit_px, orbit_pw;
#define ORBIT_PX orbit_px
#define ORBIT_PW orbit_pw
const float ORBIT_PY = 160;
const float ORBIT_PH = 668;

void Orbit_homeMetrics(float w)
{
	orbit_homeW = w;
	orbit_navW = 560 - (ORBIT_W - w) * 0.5;
	orbit_px = 64 + orbit_navW + 56;
	orbit_pw = w - orbit_px - 56;
}

void XonoticOrbitHome_resizeNotify(entity me, vector relOrigin, vector relSize, vector absOrigin, vector absSize)
{
	me.size = absSize;
	float k = Orbit_fitScale(absSize);
	float w = Orbit_fitWidth(absSize, k);
	Orbit_homeMetrics(w);
	me.orbitScale = k;
	me.orbitOrigin = eX * (0.5 * (absSize.x - w * k)) + eY * (0.5 * (absSize.y - ORBIT_H * k));

	Orbit_place(me, me.chip, w - 56 - 340, 30, 340, 68);
	float nw = orbit_navW, sw = 0.5 * (nw - 12);
	for (int i = 0; i < 4; ++i)
		Orbit_place(me, orbit_nav[i], 64, 188 + i * 100, nw, 88);
	Orbit_place(me, orbit_nav[4], 64, 592, sw, 56);
	Orbit_place(me, orbit_nav[5], 64 + sw + 12, 592, sw, 56);

	for (int s = 0; s < 3; ++s)
		Orbit_place(me, Orbit_serverRow(me, s), ORBIT_PX + 48, ORBIT_PY + 364 + s * 58, ORBIT_PW - 96, 52);
	if (me.hubLayout)
	{
		// Multijugador: «Jugar ahora», los servidores y tres acciones en una fila
		float w3 = (ORBIT_PW - 96 - 2 * 16) / 3;
		Orbit_place(me, me.cta, ORBIT_PX + 48, ORBIT_PY + 210, ORBIT_PW - 96, 96);
		Orbit_place(me, me.row0, ORBIT_PX + 48, ORBIT_PY + 552, w3, 56);
		Orbit_place(me, me.row1, ORBIT_PX + 48 + (w3 + 16), ORBIT_PY + 552, w3, 56);
		Orbit_place(me, me.row2, ORBIT_PX + 48 + 2 * (w3 + 16), ORBIT_PY + 552, w3, 56);
	}
	else
	{
		Orbit_place(me, me.cta, ORBIT_PX + 48, ORBIT_PY + 262, ORBIT_PW - 96, 104);
		Orbit_place(me, me.row0, ORBIT_PX + 48, ORBIT_PY + 392, ORBIT_PW - 96, 56);
		Orbit_place(me, me.row1, ORBIT_PX + 48, ORBIT_PY + 460, ORBIT_PW - 96, 56);
		Orbit_place(me, me.row2, ORBIT_PX + 48, ORBIT_PY + 528, ORBIT_PW - 96, 56);
	}

	SUPER(XonoticOrbitHome).resizeNotify(me, relOrigin, relSize, absOrigin, absSize);
}

// la pantalla de inicio se extiende a todo el ancho de la ventana
void Orbit_fitHome(entity mainwin)
{
	entity h = mainwin.mainNexposee;
	if (!h || !h.instanceOfXonoticOrbitHome)
		return;
	float ext = max(1, realconwidth / conwidth);
	if (h.orbitExt == ext)
		return;
	h.orbitExt = ext;
	vector o = '0 0 0', sz = '1 1 0';
	o.x = -0.5 * (ext - 1);
	sz.x = ext;
	h.Container_origin = o;
	h.Container_size = sz;
	h.ModalController_initialOrigin = o;
	h.ModalController_initialSize = sz;
	for (int s = 0; s < ORBIT_SECTIONS; ++s)
	{
		entity d = orbit_dialog[s];
		if (!d || !d.orbitFullscreen)
			continue;
		d.Container_origin = o;
		d.Container_size = sz;
		d.ModalController_initialOrigin = o;
		d.ModalController_initialSize = sz;
	}
	mainwin.resizeNotify(mainwin, '0 0 0', eX * conwidth + eY * conheight, '0 0 0', eX * conwidth + eY * conheight);
}

// ---------------------------------------------------------------- dibujo

void Orbit_fillPx(entity me, float x, float y, float w, float h, vector col, float a)
{
	draw_Fill(Orbit_pos(me, x, y), Orbit_size(me, w, h), col, a);
}

void Orbit_drawBracket(entity me, float x, float y, float dx, float dy)
{
	// esquina en L: (x, y) es el vértice; dx/dy indican hacia dónde salen los brazos
	float len = 44, th = 2;
	Orbit_fillPx(me, ((dx > 0) ? x : x - len), y - ((dy > 0) ? 0 : th), len, th, ORBIT_C_BRACKET, 0.9);
	Orbit_fillPx(me, x - ((dx > 0) ? 0 : th), ((dy > 0) ? y : y - len), th, len, ORBIT_C_BRACKET, 0.9);
}

// tecla del pie de pantalla; devuelve dónde empieza la siguiente
// id: 0 = only a hint, 1 = ENTER, 2 = ESC (those two can be clicked)
float Orbit_drawHint(entity me, float hx, float hy, string key, string label, int id)
{
	float k = me.orbitScale;
	vector fs = Orbit_size(me, 13, 13);
	float kw = draw_TextWidth(key, false, fs) * me.size.x / k + 16;
	bool hot = (id && me.hintHover == id && me.ModalController_state == 1);
	Orbit_fillPx(me, hx, hy - 4, kw, 22, (hot ? ORBIT_C_ORANGE : ORBIT_C_LINE), (hot ? 0.4 : 0.2));
	Orbit_fillPx(me, hx, hy + 17, kw, 1, (hot ? ORBIT_C_ORANGE : ORBIT_C_LINE), (hot ? 1 : 0.45));
	draw_Text(Orbit_pos(me, hx + 8, hy), key, fs, '0.93 0.97 1', 1, false);
	float x0 = hx;
	hx += kw + 10;
	hx += Orbit_drawSpaced(Orbit_pos(me, hx, hy), label, fs, (hot ? ORBIT_C_CTA : ORBIT_C_LABEL), 1, 2 * k / me.size.x) * me.size.x / k;
	if (id == 1)
	{
		me.hintEnterX0 = x0;
		me.hintEnterX1 = hx;
	}
	else if (id == 2)
	{
		me.hintEscX0 = x0;
		me.hintEscX1 = hx;
	}
	return hx + 30;
}

// cabecera «En línea ahora» del panel de Multijugador y, si no hay servidores que mostrar, por qué
void Orbit_drawOnline(entity me, float px0)
{
	float k = me.orbitScale;
	float hy = ORBIT_PY + 336;
	bool live = (me.onlineHumans > 0);
	bool waiting = (!live && !Orbit_onlineSettled(me));
	string dots = substring("...", 0, 1 + floor(time * 3) % 3);

	Orbit_fillPx(me, px0, hy + 4, 8, 8, (live ? ORBIT_C_GOOD : ORBIT_C_LINE), ((live || waiting) ? 0.6 + 0.4 * sin(time * 4) : 0.5));
	vector fs = Orbit_size(me, 15, 15);
	Orbit_drawSpaced(Orbit_pos(me, px0 + 20, hy), _("ONLINE NOW"), fs, ORBIT_C_LABEL, 1, 3 * k / me.size.x);
	string st = "";
	if (live)
		st = strcat(((me.onlineHumans == 1) ? _("1 PLAYER") : sprintf(_("%d PLAYERS"), me.onlineHumans)), "  \xC2\xB7  ",
			((me.onlineServers == 1) ? _("1 SERVER") : sprintf(_("%d SERVERS"), me.onlineServers)));
	else if (waiting)
		st = strcat(_("SEARCHING"), dots);
	if (st != "")
	{
		vector p = Orbit_pos(me, ORBIT_PX + ORBIT_PW - 48, hy);
		p.x -= Orbit_spacedWidth(st, fs, 2 * k / me.size.x);
		Orbit_drawSpaced(p, st, fs, (live ? ORBIT_C_TEXT : ORBIT_C_LABEL), 1, 2 * k / me.size.x);
	}
	Orbit_fillPx(me, ORBIT_PX + 48, hy + 24, ORBIT_PW - 96, 1, ORBIT_C_LINE, 0.25);

	if (!me.srv0.orbitHidden)
		return;
	string msg = "", sub = "";
	if (waiting)
		msg = strcat(_("Asking the servers who is playing"), dots);
	else if (me.onlineReplies == 0)
		msg = _("No server answered. Check your internet connection.");
	else
	{
		msg = (live ? _("The servers with players are full or too far away.") : _("Nobody is playing online right now."));
		sub = _("Play now starts a match against bots in the meantime.");
	}
	fs = Orbit_size(me, 19, 19);
	draw_Text(Orbit_pos(me, px0, ORBIT_PY + 384), msg, fs, ORBIT_C_DESC, 1, false);
	if (sub != "")
	{
		fs = Orbit_size(me, 16, 16);
		draw_Text(Orbit_pos(me, px0, ORBIT_PY + 416), sub, fs, ORBIT_C_SUB, 1, false);
	}
}

void XonoticOrbitHome_draw(entity me)
{
	float k = me.orbitScale;
	vector fs, p;
	entity f = me.focusedChild;

	// en partida, un velo para que el juego no compita con el menú
	if (gamestatus & (GAME_ISSERVER | GAME_CONNECTED))
		draw_Fill('0 0 0', '1 1 0', '0.01 0.03 0.07', 0.8);

	// el panel sigue a la sección enfocada (con el ratón espera un instante,
	// para no cambiar de panel al pasar por encima camino del panel)
	if (f && (f.orbitKind == ORBIT_NAV || f.orbitKind == ORBIT_SMALL))
	{
		if (f != me.hoverNav)
		{
			me.hoverNav = f;
			me.hoverTime = time;
		}
		if (f.orbitIndex != me.section && time - me.hoverTime >= 0.12)
			me.selectSection(me, f.orbitIndex);
	}
	else
		me.hoverNav = NULL;
	if (me.section == 5 && me.leaveVisible != boolean(gamestatus & (GAME_ISSERVER | GAME_CONNECTED)))
		me.selectSection(me, 5);
	if (me.section == 1 && me.hubLayout != Orbit_hubWanted(me))
		me.selectSection(me, 1);
	Orbit_onlineFrame(me);
	if (me.orbitRelayout && me.size.x > 0)
	{
		me.orbitRelayout = false;
		me.resizeNotify(me, me.ModalController_initialOrigin, me.ModalController_initialSize, me.origin, me.size);
	}

	// ---- cabecera
	vector lsz = draw_PictureSize(strcat(ORBIT_GFX, "logo"));
	float lw = 380, lh = (lsz.x > 0) ? 380 * lsz.y / lsz.x : 97;
	draw_Picture(Orbit_pos(me, 52, 64 - 0.5 * lh), strcat(ORBIT_GFX, "logo"), Orbit_size(me, lw, lh), '1 1 1', 1);

	p = Orbit_pos(me, 0, 126);
	p.x = 0;
	vector hs = Orbit_size(me, 0, 6);
	hs.x = 1;
	draw_Picture(p, strcat(ORBIT_GFX, "hline"), hs, '1 1 1', 1);
	Orbit_fillPx(me, 56, 127, 150, 3, ORBIT_C_ORANGE, 1);

	// ---- regla lateral
	for (int t = 0; t <= 27; ++t)
	{
		bool major = (t == 0 || t == 4 || t == 8 || t == 12 || t == 16 || t == 20 || t == 24);
		Orbit_fillPx(me, 24, 160 + t * 24, (major ? 14 : 8), 1, ORBIT_C_LINE, (major ? 0.45 : 0.3));
	}
	Orbit_fillPx(me, 24, 160, 1, 668, ORBIT_C_LINE, 0.18);

	// ---- título de la columna
	Orbit_fillPx(me, 64, 167, 28, 2, ORBIT_C_ORANGE, 1);
	fs = Orbit_size(me, 15, 15);
	Orbit_drawSpaced(Orbit_pos(me, 102, 160), _("MAIN MENU"), fs, ORBIT_C_LABEL, 1, 4 * k / me.size.x);

	// ---- unión entre la sección elegida y el panel (créditos queda a la izquierda de salir)
	if (me.section != 4)
	{
		float ny = (me.section < 4) ? 188 + me.section * 100 + 44 : 620;
		Orbit_fillPx(me, 64 + orbit_navW, ny - 1, ORBIT_PX - 64 - orbit_navW, 2, ORBIT_C_ORANGE, 0.55);
		Orbit_fillPx(me, ORBIT_PX - 6, ny - 4, 6, 8, ORBIT_C_ORANGE, 0.9);
	}

	// ---- panel
	float B = 56;
	float inset = B * 20 / 128;
	vector po = Orbit_pos(me, ORBIT_PX - inset, ORBIT_PY - inset);
	vector ps = Orbit_size(me, ORBIT_PW + 2 * inset, ORBIT_PH + 2 * inset);
	draw_BorderPicture(po, strcat(ORBIT_GFX, "panel"), ps, '1 1 1', 1, Orbit_size(me, B, B));
	Orbit_drawBracket(me, ORBIT_PX - 10, ORBIT_PY - 10, 1, 1);
	Orbit_drawBracket(me, ORBIT_PX + ORBIT_PW + 10, ORBIT_PY + ORBIT_PH + 10, -1, -1);

	// contenido del panel: aparece con un fundido y un desplazamiento corto
	float a = bound(0, (time - me.sectionTime) / 0.22, 1);
	float slide = (1 - a) * (1 - a) * 28;
	float px0 = ORBIT_PX + 48 + slide;
	float save = draw_alpha;
	draw_alpha *= a;

	fs = Orbit_size(me, 15, 15);
	string kick = strcat(sprintf("%02d", me.section + 1), "  //  ", Orbit_sectionKicker(me.section));
	Orbit_drawSpaced(Orbit_pos(me, px0, ORBIT_PY + 42), kick, fs, ORBIT_C_KICKER, 1, 3 * k / me.size.x);

	draw_beginBoldFont();
	fs = Orbit_size(me, 42, 42);
	Orbit_drawSpaced(Orbit_pos(me, px0, ORBIT_PY + 66), orbit_nav[me.section].orbitTitle, fs, '1 1 1', 1, 4 * k / me.size.x);
	draw_endBoldFont();

	for (int i = 0; i < ORBIT_SECTIONS; ++i)
	{
		bool cur = (i == me.section);
		Orbit_fillPx(me, px0 + i * 42, ORBIT_PY + 124, 34, 5, (cur ? ORBIT_C_ORANGE : ORBIT_C_LINE), (cur ? 1 : 0.35));
	}
	Orbit_fillPx(me, ORBIT_PX + 48, ORBIT_PY + 148, ORBIT_PW - 96, 1, ORBIT_C_LINE, 0.25);

	fs = Orbit_size(me, 19, 19);
	p = Orbit_pos(me, px0, ORBIT_PY + 170);
	float maxw = Orbit_size(me, ORBIT_PW - 96, 0).x;
	getWrappedLine_remaining = Orbit_sectionDescription(me.section, me.hubLayout);
	for (int l = 0; l < (me.hubLayout ? 1 : 3) && getWrappedLine_remaining; ++l)
	{
		string t = getWrappedLine(maxw, fs, draw_TextWidth_WithoutColors);
		draw_Text(p, t, fs, ORBIT_C_DESC, 1, false);
		p.y += Orbit_size(me, 0, 28).y;
	}
	if (me.hubLayout)
		Orbit_drawOnline(me, px0);
	draw_alpha = save;

	// ---- música
	if (!(gamestatus & (GAME_ISSERVER | GAME_CONNECTED)) && cvar("bgmvolume") > 0 && cvar_string("menu_cdtrack") != "")
	{
		float mx = 64, my = 700;
		for (int b = 0; b < 4; ++b)
		{
			float hb = 6 + 16 * fabs(sin(time * (2.1 + 0.7 * b) + b * 1.7));
			Orbit_fillPx(me, mx + b * 7, my + 22 - hb, 4, hb, ORBIT_C_ORANGE, 0.85);
		}
		fs = Orbit_size(me, 13, 13);
		Orbit_drawSpaced(Orbit_pos(me, mx + 40, my - 2), _("NOW PLAYING"), fs, ORBIT_C_LABEL, 1, 3 * k / me.size.x);
		fs = Orbit_size(me, 17, 17);
		string track = strtoupper(strreplace("-", " ", cvar_string("menu_cdtrack")));
		draw_Text(Orbit_pos(me, mx + 40, my + 16), track, fs, ORBIT_C_TEXT, 1, false);
	}

	// ---- pie
	p = Orbit_pos(me, 0, 846);
	p.x = 0;
	vector fsz = Orbit_size(me, 0, ORBIT_H - 846);
	fsz.x = 1;
	fsz.y = 1 - p.y;
	draw_Fill(p, fsz, '0.01 0.03 0.07', 0.72);
	fsz.y = Orbit_size(me, 0, 1).y;
	draw_Fill(p, fsz, ORBIT_C_LINE, 0.25);

	fs = Orbit_size(me, 13, 13);
	float hx = 64, hy = 864;
	// Esc goes back from the actions panel; at the top it returns to the match
	// or, without one, asks whether to quit (see XonoticOrbitHome_orbitEscape)
	string esc_label = _("BACK");
	if (me.ModalController_state == 1 && !Orbit_inPanel(me, f))
		esc_label = ((gamestatus & (GAME_ISSERVER | GAME_CONNECTED)) ? _("BACK TO GAME") : _("QUIT"));
	hx = Orbit_drawHint(me, hx, hy, "\xE2\x86\x91\xE2\x86\x93", _("NAVIGATE"), 0);
	hx = Orbit_drawHint(me, hx, hy, "\xE2\x86\x92", _("ACTIONS"), 0);
	hx = Orbit_drawHint(me, hx, hy, "ENTER", _("OPEN"), 1);
	hx = Orbit_drawHint(me, hx, hy, "ESC", esc_label, 2);
#ifdef WATERMARK
	string orbit_ver = strtoupper(strreplace("-", " ", WATERMARK)); // orbit-0.1.1 -> ORBIT 0.1.1
#else
	string orbit_ver = "ORBIT";
#endif
	string ver = strcat("XONOTIC ", strtoupper(cvar_string("g_xonoticversion")), "  \xC2\xB7  ", orbit_ver);
	float vw = Orbit_spacedWidth(ver, fs, 2 * k / me.size.x);
	p = Orbit_pos(me, orbit_homeW - 56, hy);
	p.x -= vw;
	Orbit_drawSpaced(p, ver, fs, '0.50 0.65 0.80', 1, 2 * k / me.size.x);

	// ---- botones (hijos); el panel se funde con la sección
	float pa = a;
	me.cta.Container_alpha = pa;
	me.row0.Container_alpha = me.row0.orbitHidden ? 0 : pa;
	me.row1.Container_alpha = me.row1.orbitHidden ? 0 : pa;
	me.row2.Container_alpha = me.row2.orbitHidden ? 0 : pa;
	for (int r = 0; r < 3; ++r)
	{
		entity sr = Orbit_serverRow(me, r);
		sr.Container_alpha = sr.orbitHidden ? 0 : pa;
	}

	SUPER(XonoticOrbitHome).draw(me);
}

// ---------------------------------------------------------------- teclado

bool Orbit_inPanel(entity me, entity e)
{
	return e && (e == me.cta || e == me.row0 || e == me.row1 || e == me.row2
		|| e == me.srv0 || e == me.srv1 || e == me.srv2);
}

// botones del panel de arriba abajo
const int ORBIT_PANEL_ITEMS = 7;
entity Orbit_panelItem(entity me, int i)
{
	switch (i)
	{
		case 0: return me.cta;
		case 1: return me.srv0;
		case 2: return me.srv1;
		case 3: return me.srv2;
		case 4: return me.row0;
		case 5: return me.row1;
		case 6: return me.row2;
	}
	return NULL;
}

entity Orbit_panelStep(entity me, entity from, int dir)
{
	int cur = 0;
	for (int i = 0; i < ORBIT_PANEL_ITEMS; ++i)
		if (Orbit_panelItem(me, i) == from)
			cur = i;
	if (me.hubLayout && cur >= 4)
	{
		// en Multijugador las tres acciones de abajo van en una sola fila
		if (dir > 0)
			return from;
		cur = 4;
	}
	for (int j = cur + dir; j >= 0 && j < ORBIT_PANEL_ITEMS; j += dir)
		if (!Orbit_panelItem(me, j).orbitHidden)
			return Orbit_panelItem(me, j);
	return from;
}

float XonoticOrbitHome_keyDown(entity me, float key, float ascii, float shift)
{
	entity f = me.focusedChild;
	bool up = (key == K_UPARROW || key == K_KP_UPARROW);
	bool down = (key == K_DOWNARROW || key == K_KP_DOWNARROW);
	bool left = (key == K_LEFTARROW || key == K_KP_LEFTARROW);
	bool right = (key == K_RIGHTARROW || key == K_KP_RIGHTARROW);

	if (key == K_ESCAPE)
	{
		if (!Orbit_inPanel(me, f) && (gamestatus & (GAME_ISSERVER | GAME_CONNECTED)))
			return 0; // en partida, menu.qc cierra el menú
		me.orbitEscape(me);
		return 1;
	}
	if (up || down)
	{
		if (Orbit_inPanel(me, f))
		{
			me.setFocus(me, Orbit_panelStep(me, f, down ? 1 : -1));
			return 1;
		}
		int i = me.section;
		if (f && (f.orbitKind == ORBIT_NAV || f.orbitKind == ORBIT_SMALL))
		{
			i = f.orbitIndex + (down ? 1 : -1);
			if (i < 0)
				i = ORBIT_SECTIONS - 1;
			if (i >= ORBIT_SECTIONS)
				i = 0;
		}
		me.setFocus(me, orbit_nav[i]);
		if (i != me.section)
			me.selectSection(me, i);
		return 1;
	}
	if (right)
	{
		if (f == orbit_nav[4])
		{
			me.setFocus(me, orbit_nav[5]);
			me.selectSection(me, 5);
		}
		else if (me.hubLayout && (f == me.row0 || f == me.row1))
			me.setFocus(me, ((f == me.row0) ? me.row1 : me.row2));
		else if (!Orbit_inPanel(me, f))
			me.setFocus(me, me.cta);
		return 1;
	}
	if (left)
	{
		if (me.hubLayout && (f == me.row1 || f == me.row2))
			me.setFocus(me, ((f == me.row2) ? me.row1 : me.row0));
		else if (Orbit_inPanel(me, f))
			me.setFocus(me, orbit_nav[me.section]);
		else if (f == orbit_nav[5])
		{
			me.setFocus(me, orbit_nav[4]);
			me.selectSection(me, 4);
		}
		return 1;
	}
	return SUPER(XonoticOrbitHome).keyDown(me, key, ascii, shift);
}

// Esc: from the actions panel back to the sections; at the top, back to the
// match if there is one, otherwise the quit confirmation
void XonoticOrbitHome_orbitEscape(entity me)
{
	if (Orbit_inPanel(me, me.focusedChild))
	{
		me.setFocus(me, orbit_nav[me.section]);
		return;
	}
	if (gamestatus & (GAME_ISSERVER | GAME_CONNECTED))
	{
		m_hide();
		return;
	}
	m_play_click_sound(MENU_SOUND_OPEN);
	Orbit_NavClick(orbit_nav[5], orbit_dialog[5]);
}

// Enter: activate the focused item, or the selected section if none is focused
void XonoticOrbitHome_orbitEnter(entity me)
{
	entity f = me.focusedChild;
	if (!f)
		f = orbit_nav[me.section];
	if (f.disabled || f.orbitHidden)
		return;
	me.setFocus(me, f);
	f.keyDown(f, K_ENTER, 13, 0);
}

// which clickable footer hint is under the pointer (0 = none, 1 = ENTER, 2 = ESC)
int Orbit_hintAt(entity me, vector pos)
{
	float x = (pos.x * me.size.x - me.orbitOrigin.x) / me.orbitScale;
	float y = (pos.y * me.size.y - me.orbitOrigin.y) / me.orbitScale;
	if (y < 852 || y > 892)
		return 0;
	if (x >= me.hintEnterX0 && x < me.hintEnterX1)
		return 1;
	if (x >= me.hintEscX0 && x < me.hintEscX1)
		return 2;
	return 0;
}

float XonoticOrbitHome_mouseMove(entity me, vector pos)
{
	me.hintHover = Orbit_hintAt(me, pos);
	return SUPER(XonoticOrbitHome).mouseMove(me, pos);
}

float XonoticOrbitHome_mousePress(entity me, vector pos)
{
	me.hintPressed = Orbit_hintAt(me, pos);
	if (me.hintPressed)
		return 1;
	return SUPER(XonoticOrbitHome).mousePress(me, pos);
}

float XonoticOrbitHome_mouseRelease(entity me, vector pos)
{
	int h = me.hintPressed;
	if (!h)
		return SUPER(XonoticOrbitHome).mouseRelease(me, pos);
	me.hintPressed = 0;
	if (Orbit_hintAt(me, pos) == h)
	{
		if (h == 1)
			me.orbitEnter(me);
		else
			me.orbitEscape(me);
	}
	return 1;
}

// ---------------------------------------------------------------- creación

void XonoticOrbitHome_configureOrbitHome(entity me, entity mainwin)
{
	orbit_t_campaign = Orbit_findClass("XonoticSingleplayerDialog");
	orbit_t_create = Orbit_findClass("XonoticServerCreateTab");
	orbit_t_guide = Orbit_findClass("XonoticGuideTab");
	orbit_t_servers = Orbit_findClass("XonoticServerListTab");
	orbit_t_profile = Orbit_findClass("XonoticProfileTab");
	orbit_t_demos = Orbit_findClass("XonoticDemoBrowserTab");
	orbit_t_screenshots = Orbit_findClass("XonoticScreenshotBrowserTab");
	orbit_t_music = Orbit_findClass("XonoticMusicPlayerTab");
	orbit_t_settings = Orbit_findClass("XonoticSettingsDialog");
	orbit_t_graphics = Orbit_findClass("XonoticGraphicsSettingsTab");
	orbit_t_input = Orbit_findClass("XonoticInputSettingsTab");
	orbit_t_audio = Orbit_findClass("XonoticAudioSettingsTab");
	orbit_t_credits = Orbit_findClass("XonoticCreditsDialog");
	orbit_slist = Orbit_findClass("XonoticServerList");
	registercvar("menu_orbit_online", "1", 0);

	entity e;
	me.chip = e = Orbit_makeButton(me, ORBIT_CHIP, -1);
	e.onClick = Orbit_OpenTarget;
	e.onClickEntity = orbit_t_profile;
	me.addItem(me, e, '0 0 0', '0.1 0.1 0', 1);

	for (int i = 0; i < ORBIT_SECTIONS; ++i)
	{
		orbit_nav[i] = e = Orbit_makeButton(me, ((i < 4) ? ORBIT_NAV : ORBIT_SMALL), i);
		e.orbitNumber = strzone(sprintf("%02d", i + 1));
		e.onClick = Orbit_NavClick;
		e.onClickEntity = orbit_dialog[i];
		me.addItem(me, e, '0 0 0', '0.1 0.1 0', 1);
	}
	orbit_nav[0].orbitTitle = _("SINGLEPLAYER");
	orbit_nav[0].orbitSubtitle = _("Bots, campaign and offline matches");
	orbit_nav[1].orbitTitle = _("MULTIPLAYER");
	orbit_nav[1].orbitSubtitle = _("Online servers, your matches and profile");
	orbit_nav[2].orbitTitle = _("MEDIA");
	orbit_nav[2].orbitSubtitle = _("Demos, screenshots and music");
	orbit_nav[3].orbitTitle = _("SETTINGS");
	orbit_nav[3].orbitSubtitle = _("Graphics, controls and audio");
	orbit_nav[4].orbitTitle = _("CREDITS");
	orbit_nav[5].orbitTitle = _("QUIT");

	me.cta = e = Orbit_makeButton(me, ORBIT_CTA, -1);
	me.addItem(me, e, '0 0 0', '0.1 0.1 0', 1);
	me.row0 = e = Orbit_makeButton(me, ORBIT_ROW, -1);
	me.addItem(me, e, '0 0 0', '0.1 0.1 0', 1);
	me.row1 = e = Orbit_makeButton(me, ORBIT_ROW, -1);
	me.addItem(me, e, '0 0 0', '0.1 0.1 0', 1);
	me.row2 = e = Orbit_makeButton(me, ORBIT_ROW, -1);
	me.addItem(me, e, '0 0 0', '0.1 0.1 0', 1);
	for (int r = 0; r < 3; ++r)
	{
		e = Orbit_makeButton(me, ORBIT_SERVER, r);
		e.onClick = Orbit_JoinRow;
		e.onClickEntity = e;
		e.orbitHidden = true;
		e.disabled = true;
		me.addItem(me, e, '0 0 0', '0.1 0.1 0', 1);
		switch (r)
		{
			case 0: me.srv0 = e; break;
			case 1: me.srv1 = e; break;
			default: me.srv2 = e; break;
		}
	}

	me.selectSection(me, 0);
	me.sectionTime = -1;
}

entity makeXonoticOrbitHome(entity mainwin)
{
	entity me = NEW(XonoticOrbitHome);
	me.configureOrbitHome(me, mainwin);
	return me;
}
