#include "dialog_settings.qh"

#include "dialog_settings_graphics.qh"
#include "dialog_settings_audio.qh"
#include "dialog_settings_game.qh"
#include "dialog_settings_input.qh"
#include "dialog_settings_user.qh"
#include "dialog_settings_misc.qh"

#include "tabcontroller.qh"

void XonoticSettingsDialog_fill(entity me)
{
	// Orbit: pestañas y pie del marco (orbit_frame.qc)
	entity mc = makeXonoticTabController(me.rows - 2.5);
	me.orbitTabs = mc;
	Orbit_frameTab(me, mc, _("Graphics"), makeXonoticGraphicsSettingsTab());
	Orbit_frameTab(me, mc, _("Game"),     makeXonoticGameSettingsTab());
	Orbit_frameTab(me, mc, _("Input"),    makeXonoticInputSettingsTab());
	Orbit_frameTab(me, mc, _("Audio"),    makeXonoticAudioSettingsTab());
	Orbit_frameTab(me, mc, _("User"),     makeXonoticUserSettingsTab());
	Orbit_frameTab(me, mc, _("Misc"),     makeXonoticMiscSettingsTab());
	me.addItem(me, mc, '0 0 0', '1 1 0', 1);
	me.orbitBack = Orbit_frameBack(me);
}
