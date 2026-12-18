#include "dialog_media.qh"
#include "dialog_media_guide.qh"
#include "dialog_media_demo.qh"
#include "dialog_media_screenshot.qh"
#include "dialog_media_musicplayer.qh"
#include "tabcontroller.qh"

void XonoticMediaDialog_fill(entity me)
{
	// Orbit: pestañas y pie del marco (orbit_frame.qc)
	entity mc = makeXonoticTabController(me.rows - 1);
	me.orbitTabs = mc;
	Orbit_frameTab(me, mc, _("Guide"),        makeXonoticGuideTab());
	Orbit_frameTab(me, mc, _("Demos"),        makeXonoticDemoBrowserTab());
	Orbit_frameTab(me, mc, _("Screenshots"),  makeXonoticScreenshotBrowserTab());
	Orbit_frameTab(me, mc, _("Music Player"), makeXonoticMusicPlayerTab());
	me.addItem(me, mc, '0 0 0', '1 1 0', 1);
	me.orbitBack = Orbit_frameBack(me);
}
