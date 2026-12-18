#include "dialog_quit.qh"

#include "textlabel.qh"
#include "commandbutton.qh"
#include "leavematchbutton.qh"
#include "button.qh"

void XonoticQuitDialog_fill(entity me)
{
	entity e;
	me.TR(me);
		me.TD(me, 1.4, 1, e = me.orbitQuit = makeXonoticCommandButton(_("Quit Xonotic"), '1 0 0', "echo ]quit; quit", 0));
		me.TD(me, 1.4, 1, e = me.orbitLeave = makeXonoticLeaveMatchButton('0 0 0', COMMANDBUTTON_CLOSE));
		me.TD(me, 1.4, 1, e = me.orbitCancel = makeXonoticButton(_("Cancel"), '0 0 0'));
			e.onClick = Dialog_Close;
			e.onClickEntity = me;
			e.preferredFocusPriority = 1;
}

void XonoticQuitDialog_draw(entity me)
{
	bool inMatch = boolean(gamestatus & (GAME_ISSERVER | GAME_CONNECTED));
	me.orbitKicker = strcat("06  //  ", Orbit_sectionKicker(5));
	me.orbitText = (inMatch ? _("You are in a match: you can leave it and keep Xonotic open.") : _("Your settings are saved automatically."));
	// fuera de partida no hay nada que abandonar
	me.orbitLeave.disabled = !inMatch;
	me.orbitLeave.Container_alpha = (inMatch ? 1 : 0);
	// fuera de partida, los otros dos botones se juntan en el centro
	float lay = (inMatch ? 1 : 0);
	if (me.orbitLayout != lay)
	{
		me.orbitLayout = lay;
		float mid = me.orbitLeave.orbitBodyO.x, s = me.itemSpacing.x * (inMatch ? 1 : 0.5);
		Orbit_bodyMoveX(me, me.orbitQuit, mid - s);
		Orbit_bodyMoveX(me, me.orbitCancel, mid + s);
		if (!inMatch && me.focusedChild == me.orbitLeave)
			me.setFocus(me, me.orbitCancel);
	}
	SUPER(XonoticQuitDialog).draw(me);
}
