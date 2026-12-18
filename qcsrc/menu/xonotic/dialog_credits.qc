#include "dialog_credits.qh"

#include "credits.qh"
#include "button.qh"
#include "../item/dialog.qh"

void XonoticCreditsDialog_fill(entity me)
{
	// Orbit: sin el botón «OK»; el pie del marco tiene ESC
	me.TR(me);
		me.TD(me, me.rows, me.columns, me.creditsList = makeXonoticCreditsList());
	me.orbitBack = Orbit_frameBack(me);
}
void XonoticCreditsDialog_focusEnter(entity me)
{
	me.creditsList.scrolling = time + 1;
}
