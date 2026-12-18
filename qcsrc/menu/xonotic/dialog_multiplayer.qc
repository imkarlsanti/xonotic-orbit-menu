#include "dialog_multiplayer.qh"

#include "tabcontroller.qh"
#include "dialog_multiplayer_join.qh"
#include "dialog_multiplayer_create.qh"
#include "dialog_multiplayer_profile.qh"

void XonoticMultiplayerDialog_fill(entity me)
{
	// Orbit: pestañas y pie del marco (orbit_frame.qc)
	entity mc = makeXonoticTabController(me.rows - 1);
	me.orbitTabs = mc;
	Orbit_frameTab(me, mc, _("Servers"), makeXonoticServerListTab());
	Orbit_frameTab(me, mc, _("Create"),  makeXonoticServerCreateTab());
	Orbit_frameTab(me, mc, _("Profile"), makeXonoticProfileTab());
	me.addItem(me, mc, '0 0 0', '1 1 0', 1);
	me.orbitBack = Orbit_frameBack(me);
}
