#include "dialog_multiplayer_profile.qh"

#include "playermodel.qh"
#include "statslist.qh"
#include "languagelist.qh"
#include "textlabel.qh"
#include "commandbutton.qh"
#include "inputbox.qh"
#include "colorpicker.qh"
#include "charmap.qh"
#include "colorbutton.qh"
#include "checkbox.qh"
#include "radiobutton.qh"

entity makeXonoticProfileTab()
{
	entity me = NEW(XonoticProfileTab);
	me.configureDialog(me);
	return me;
}

void language_selector_click(entity me, entity btn)
{
	localcmd("\nmenu_cmd languageselect\n");
}
void XonoticProfileTab_fill(entity me)
{
	entity e, pms, label, box;
	float i;
	entity profileApplyButton = makeXonoticCommandButton(_("Apply immediately"), '0 0 0',
		"color -1 -1; " // apply colors contained in _cl_color
		"name \"$_cl_name\"; "
		"playermodel $_cl_playermodel; "
		"playerskin $_cl_playerskin"
		, COMMANDBUTTON_APPLY);
		profileApplyButton.disableOnClick = true;
		profileApplyButton.disabled = true;

	// Orbit: tres columnas; a la izquierda el nombre y los colores, en el
	// centro el modelo y a la derecha las estadísticas y el idioma
	float C1 = 3.75, C2 = 6.3;
	float W0 = 3.45, W1 = 2.25, W2 = me.columns - C2;

	// ---- nombre
	me.gotoRC(me, 0.4, 0);
		me.TD(me, 1, W0, me.playerNameLabel = makeXonoticHeaderLabel(_("Name")));
	me.gotoRC(me, 1.4, 0);
		me.TD(me, 1.2, W0, label = makeXonoticTextLabel(0.5, string_null));
			label.allowCut = true;
			label.allowColors = true;
			label.alpha = 1;
			label.isBold = true;
			label.fontSize = SKINFONTSIZE_TITLE;
	me.gotoRC(me, 2.8, 0);
		me.TD(me, 1, W0, box = makeXonoticInputBox_T(1, "_cl_name",
			_("Name under which you will appear in the game")));
			box.forbiddenCharacters = "\r\n\\\"$"; // don't care, isn't getting saved
			box.maxLength = -127; // negative means encoded length in bytes
			box.saveImmediately = false;  // Sorry, can't do this, it spams "name" commands.
			box.enableClearButton = false;
			box.applyButton = profileApplyButton;
			label.textEntity = box;
	me.gotoRC(me, 4.1, 0);
		me.TD(me, 6, 1.1, e = makeXonoticColorpicker(box));
		me.TDempty(me, 0.1);
		me.TD(me, 6, W0 - 1.2, e = makeXonoticCharmap(box));

	// ---- colores, uno al lado del otro
	me.gotoRC(me, 11.3, 0);
		me.TD(me, 1, 1.65, e = makeXonoticHeaderLabel(_("Glowing color")));
		me.TDempty(me, 0.15);
		me.TD(me, 1, 1.65, e = makeXonoticHeaderLabel(_("Detail color")));
	for(i = 0; i < 15; ++i)
	{
		float r = 12.5 + floor(i / 5) * 1.35, c = mod(i, 5) * 0.33;
		me.gotoRC(me, r, c);
		me.TDNoMargin(me, 1.2, 0.3, e = makeXonoticColorButton(1, 0, i), '0 1 0');
			e.applyButton = profileApplyButton;
		me.gotoRC(me, r, 1.8 + c);
		me.TDNoMargin(me, 1.2, 0.3, e = makeXonoticColorButton(2, 1, i), '0 1 0');
			e.applyButton = profileApplyButton;
	}

	// ---- modelo
	pms = makeXonoticPlayerModelSelector();
	me.gotoRC(me, 0.4, C1);
		me.TD(me, 1, W1, e = makeXonoticHeaderLabel(_("Model")));
	me.gotoRC(me, 1.4, C1);
		me.TD(me, 1.2, 0.4, e = makeXonoticButton("<<", '0 0 0'));
			e.onClick = PlayerModelSelector_Prev_Click;
			e.onClickEntity = pms;
			e.applyButton = profileApplyButton;
		me.TD(me, 1.2, W1 - 0.8, e = makeXonoticTextLabel(0.5, ""));
			e.colorL = SKINCOLOR_MODELTITLE;
			e.alpha = SKINALPHA_MODELTITLE;
			e.isBold = true;
			e.fontSize = SKINFONTSIZE_TITLE;
			pms.titleLabel = e;
		me.TD(me, 1.2, 0.4, e = makeXonoticButton(">>", '0 0 0'));
			e.onClick = PlayerModelSelector_Next_Click;
			e.onClickEntity = pms;
			e.applyButton = profileApplyButton;
	me.gotoRC(me, 2.9, C1);
#ifdef XONVOTE186
		me.TD(me, 15.6, W1, pms);
	me.gotoRC(me, 18.7, C1);
		me.TD(me, 1, W1, e = makeXonoticTextLabel(0.5, ""));
			e.fontSize = SKINFONTSIZE_NORMAL;
			pms.controlledTextLabel = e;
#else
		me.TD(me, 16.6, W1, pms);
#endif

	// ---- estadísticas
	me.gotoRC(me, 0.4, C2);
		me.TD(me, 1, W2, e = makeXonoticHeaderLabel(_("Statistics")));
	me.gotoRC(me, 1.6, C2);
		me.TD(me, 1, W2, e = makeXonoticCheckBox(0, "cl_allow_uidtracking", _("Allow player statistics to track your client")));
			e.sendCvars = true;
	me.gotoRC(me, 2.6, C2);
		me.TD(me, 1, W2, e = makeXonoticCheckBox(0, "cl_allow_uid2name", _("Allow player statistics to use your nickname")));
			e.sendCvars = true;
			setDependent(e, "cl_allow_uidtracking", 1, 1);
	me.gotoRC(me, 3.6, C2);
		me.TD(me, 1, W2, e = makeXonoticCheckBox(0, "cl_allow_uidranking", _("Allow player statistics to rank you in leaderboards")));
			e.sendCvars = true;
			setDependent(e, "cl_allow_uidtracking", 1, 1);
	entity unranked_textlabel = makeXonoticHeaderLabel(""); // text will be set by statslist
	me.gotoRC(me, 5, C2);
		me.TD(me, 11.2, W2, statslist = makeXonoticStatsList());
			statslist.controlledTextLabel = unranked_textlabel;
	me.gotoRC(me, 16.4, C2);
		me.TD(me, 1, W2, unranked_textlabel);
			unranked_textlabel.align = 1;
	me.gotoRC(me, 18.3, C2 + 0.4);
		me.TD(me, 1.2, W2 - 0.8, e = makeXonoticButton(_("Select language..."), '0 0 0'));
			e.onClick = language_selector_click;
			e.onClickEntity = me;

	me.gotoRC(me, me.rows - 1, 0);
		me.TD(me, 1, me.columns, profileApplyButton);
}

void XonoticProfileTab_draw(entity me)
{
	// Orbit: una tarjeta detrás de cada columna
	Orbit_drawCard(me, 0.3, 0, 10.1, 3.45);
	Orbit_drawCard(me, 11.2, 0, 8.4, 3.45);
	Orbit_drawCard(me, 0.3, 3.75, 19.3, 2.25);
	Orbit_drawCard(me, 0.3, 6.3, 19.3, me.columns - 6.3);
	SUPER(XonoticProfileTab).draw(me);
}
