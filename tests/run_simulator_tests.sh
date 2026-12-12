#!/bin/bash
set -euo pipefail
udid=$1
mode=$2
case "$mode" in
  smoke) argument=-autoSmoke; names="01-listening 02-video 03-lyrics 04-queue 05-fullscreen 06-queue-filter 07-search 08-enqueue 09-rowplay 10-nowplaying 11-share 12-comments 13-quickaction 14-sharecard 15-library 16-restart 17-videotoggle 18-history-remove 19-radio-seeds 20-radio-start 21-radio-ui 22-lyrics-immersive 23-recap 24-recap-share 25-supermix 26-history-page 27-search-history 28-history-search 29-history-artist 30-scheme 31-playlist-select 32-queue-undo 33-block-artist 34-danmaku-block 35-danmaku-density 36-danmaku-size 37-danmaku-persist 38-lyric-card 48-danmaku-offset 49-video-gravity 50-backdrop 51-abloop 52-clear-played 53-buffered-bar 55-driving 56-nerdstats 57-captions 60-library-multiselect 61-multiselect-download 62-shuffle-all 63-dedupe 64-listen-later 65-fav-import 66-liked-page 67-alias 68-cover 69-merge 70-pin 70-unpin 71-incognito 71-unincognito 72-select 72-unselect 73-dtap 73-dtap-liked 74-m3u 75-m3u-import 76-fav-sync 77-artist-radio 78-library-artists 78-library-albums 79-multi-save 80-playlist-groups 80-groups-move 81-group-playback 81-group-append 82-group-rename 82-group-merge 83-group-collapse 83-group-expand 84-group-reorder 84-group-reorder-back 85-description 85-description-edit 86-brightness 86-brightness-end 87-volume 87-volume-end 88-zoom 88-zoom-end 89-lock 89-lock-end 90-area 90-area-end 91-adjust 91-adjust-end 92-scrub 92-scrub-end 93-widget 94-link 95-frame 96-remain 97-ts 98-dedup 99-homefeed 99-homefeed-back 100-player-radio 101-comment-like 102-playlist-radio 103-comment-post 104-danmaku-send 105-danmaku-style 106-follow-up 107-danmaku-heat 107-danmaku-heat-off 108-queue-sort 109-resume-row 110-history-bucket 110-history-bucket-week 111-fav-folder-picker 111-fav-folder-picker-login 112-account 112-account-settled 113-shortcut-source 113-shortcut-source-settled 130-playlist-suggestion 130-playlist-suggestion-addrow 130-playlist-suggestion-settled 131-share-deeplink 131-share-deeplink-negative 131-share-deeplink-restored 132-share-outbound 132-share-outbound-negative 132-share-outbound-restored 133-search-duration 133-search-duration-narrow 133-search-duration-restored 134-search-hotlist 134-search-hotlist-tap 134-search-hotlist-restored 135-search-region 135-search-region-restored 136-season-save 136-season-saved-list 136-season-save-restored 137-season-section 137-season-section-restored 138-space-shelf 138-space-open 138-space-open-restored 139-search-popular 139-search-precious 139-search-precious-restored 140-intro-skip 140-intro-skip-restored 141-coin-sheet 141-coin-sheet-restored 142-outro-skip 142-outro-skip-restored 143-tags 143-tags-restored 144-danmaku-list 144-danmaku-list-restored 145-desc-stamps 145-desc-stamps-restored 147-voice-search 147-voice-search-restored 148-curated-stations 148-curated-stations-restored 149-cache-quota 149-cache-quota-gb1 150-local-import 151-offsite-bv 152-short-code 153-speed-dial 154-download-quality 154-download-quality-tier 155-skip-silence 155-skip-silence-gate 156-best-match 156-best-match-gate 157-album-detail 157-album-link 158-artist-detail 158-artist-link 159-season-detail 159-season-link 161-polish-repeat 161-polish-related 163-about-zoom 163-about-zoom-2 164-library-stats 165-queue-duration 165-queue-duration-2 166-queue-jump 166-queue-jump-2 167-haptics-toggle 167-haptics-toggle-2 168-danmaku-sender-panel 168-danmaku-sender-panel-2 169-danmaku-merge 169-danmaku-merge-2" ;;
  autotest) argument=-autoTest; names= ;;
  # feat 38: iPad-only single-marker lane for 31-ipad-split. The pane
  # renders from the regular size class with no presentation to stage,
  # so the shared marker → screenshot → ack loop below covers it
  # unchanged; the app is launched once with -autoIpadShot (never
  # re-launched mid-loop, it is in the no-restart exclusion list).
  ipad31) argument=-autoIpadShot; names="31-ipad-split" ;;
  *) exit 1 ;;
esac
bundle=com.example.youtubeMusic
container=$(xcrun simctl get_app_container "$udid" "$bundle" data)
directory="$container/Library/Caches/tmp/$mode"
mkdir -p "$directory" "$mode"
rm -f "$directory"/done.txt "$directory"/result.txt "$directory"/now-* "$directory"/ack-*
xcrun simctl terminate "$udid" "$bundle" 2>/dev/null || true
xcrun simctl launch --console "$udid" "$bundle" "$argument" > "$mode-console.txt" 2>&1 &
pid=$!
# 1200s: the probe chain keeps growing (167/168/169 ride 166's tail), and
# 48909882760 proved 900s expires mid-restore with the last screenshots
# done but the restored marker and done.txt never landing.
for ((second=0; second<1200; second++)); do
  for name in $names; do
    if [ -f "$directory/now-$name" ] && [ ! -f "$directory/ack-$name" ]; then
# 46872177096 proved the app loses foreground within seconds of launch
# on this runner: with the per-marker activation removed, ALL three
# captures showed SpringBoard. And 46869700868 showed why 1s was never
# enough: the sheet animated in while the app was backgrounded, so the
# capture grabbed the stale pre-sheet surface. Re-activate with a 3s
# settle before 01/02 — but NOT 03: run 865df98 proved a re-activation
# after the lyrics sheet is presented breaks its composited surface
# (the in-process probe still reported the sheet while the pixels
# showed the pre-sheet player). The app now presents the sheet only
# after ack-02, so 03 captures immediately at the marker while the
# foregrounded app is still compositing the live sheet. The 240s ceiling
# grew to 300s when the chain's tail gained two 20s probe windows
# (22-lyrics-immersive, 23-recap) and to 320s when 26-history-page
# became the third, and to 340s when 27-search-history joined the
# tail, and to 360s when 28-history-search joined the
# tail, and to 380s when 29-history-artist joined the
# tail; 30-scheme documented 400s but left the bound at 380 (the loop
# breaks on done.txt so it still passed), and 31-playlist-select
# finally raises it to 420s to cover both tail legs, and 32-queue-undo
# rides a third tail window (3s after 31's probe starts, +20s result
# write) that pushes the total again — 440s, and 33-block-artist rides
# a fourth tail window (3s after 32's probe starts, +20s result write)
# pushing it to 460s, and the serialized tail (32 waits for 31's ack,
# 33 for 32's) grows the end-to-end window again — 500s, and
# 34-danmaku-block rides a fifth tail window (3s after 33's probe
# starts, +45s result write) — 520s, and 35-danmaku-density rides a
# sixth tail window (3s after 34's probe starts, +45s result write) —
# 540s, and 36-danmaku-size rides a seventh tail window (3s after
# 35's probe starts, +45s result write) — 560s, and 37-danmaku-persist
# rides an eighth tail window (3s after 36's probe starts, +45s result
# write) — 580s, and 38-lyric-card rides a ninth tail window
# (3s after 37's probe starts, +45s result write) — 600s, and
# 48-danmaku-offset rides a tenth tail window (3s after 38's probe
# starts, +45s result write) — 620s, and 49-video-gravity rides an
# eleventh tail window (3s after 48's probe starts, +45s result
# write) — 640s, and 50-backdrop rides a twelfth tail window (3s
# after 49's probe starts, +45s result write) — 660s, and 51-abloop
# rides a thirteenth tail window (3s after 50's probe starts, +45s
# result write) — 680s, and 52-clear-played rides a fourteenth tail
# window (3s after 51's probe starts, +45s result write) — 700s, and
# 53-buffered-bar rides a fifteenth tail window (3s after 52's probe
# starts, result write on the probe's own completion — its network leg
# re-rides the 09 chain) — 760s, and 55-driving rides a sixteenth tail
# window (3s after 53's probe starts: the driving layer is a net-zero
# fullScreenCover — no network leg — and done.txt lands on its own
# probe's completion) — 800s, and 56-nerdstats rides a seventeenth tail
# window (3s after 55's probe starts: the stats sheet is a net-zero menu
# sheet — no network leg — and done.txt lands on its own probe's
# completion) — 800s, and 57-captions rides an eighteenth tail
# window (3s after 56's probe starts: the seeded caption is net-zero —
# no network leg — and done.txt lands on its own probe's
# completion) — 800s, and 60-library-multiselect rides a nineteenth tail
# window (3s after 57's probe starts: the multiselect sheet is net-zero —
# no network leg — and done.txt lands on its own probe's
# completion) — 800s, and 61-multiselect-download rides a twentieth tail
# window (3s after 60's probe starts: the batch download over the
# cid=0 seeded rows short-circuits before the pending table — no network
# leg — and done.txt lands on its own probe's
# completion) — 800s, and 62-shuffle-all rides a twenty-first tail
# window (3s after 61's probe starts: the takeover mounts the real
# stream via the 03-lyrics route — one real network leg — and done.txt
# lands on its own probe's
# completion) — 800s, and 63-dedupe rides a twenty-second tail window
# (3s after 62's probe starts: the dedupe over the cid=0 seeded rows
# rides the removeQueueIndices funnel — no network leg — and done.txt
# lands on its own probe's completion) — 880s, and 64-listen-later rides
# a twenty-third tail window (3s after 63's probe starts: the listen
# later toggles are LocalListenLater storage writes — no network leg —
# and done.txt lands on its own probe's completion) — 900s, and
# 66-liked-page rides a twenty-fifth tail window (3s after 65's probe
# starts: the takeover mounts the real stream via the 03-lyrics route —
# one real network leg — and done.txt lands on its own probe's
# completion) — 900s, and 67-alias rides a twenty-sixth tail window
# (3s after 66's probe starts: the alias set/remove round-trips are
# LocalAliasStore writes — no network leg — and done.txt lands on its
# own probe's completion) — 900s, and 68-cover rides a twenty-seventh
# tail window (3s after 67's probe starts: the cover set/clear
# round-trips are LocalPlaylistCoverStore writes — no network leg — and
# done.txt lands on its own probe's completion) — 900s, and 69-merge
# rides a twenty-eighth tail window (3s after 68's probe starts: the
# playlist create/merge/remove round-trips are LocalPlaylistStore
# writes — no network leg — and done.txt lands on its own probe's
# completion) — 900s, and 70-pin/70-unpin ride a twenty-ninth tail
# window (3s after 69's probe starts: the pin/unpin round-trips and the
# two probe playlists are PinnedPlaylistStore/LocalPlaylistStore writes
# — no network leg — and done.txt lands on its own probe's completion)
# — 900s, and 71-incognito/71-unincognito ride a thirtieth tail
# window (3s after 70's probe starts: the count/history round-trips are
# LocalPlayCounter/LocalPlayHistory writes seeded and restored through
# harnessSeedRecap/harnessRestoreRecap, but the two replay legs mount
# real streams through play(at:) — 03's contract, recordPlay commits
# before the mount so the gate verdict is mount-independent — and
# done.txt lands on its own probe's completion) — 900s, and
# 72-select/72-unselect ride a thirty-first tail window (3s after 71's
# probe starts: the multiselect drill lands the queue sheet straight in
# batch mode, the pre-like and batch-like round-trips are LocalLikeStore
# writes — no network leg — and done.txt lands on its own probe's
# completion) — 900s, and 73-dtap/73-dtap-liked ride a thirty-second
# tail window (3s after 72's probe starts: the double-tap like rides
# doubleTapLike on the playing track — LocalLikeStore writes — no
# network leg — and done.txt lands on its own probe's completion) —
# 900s, and 74-m3u rides a thirty-third tail window (3s after 73's
# probe starts: the export round trip is LocalPlaylistStore writes
# plus a temp-file byte compare against the pure playlistM3U
# rendering — no network leg — and done.txt lands on its own probe's
# completion) — 900s, and 75-m3u-import rides a thirty-fourth tail window (3s after 74's probe starts: the import round trip feeds a pure m3u text through importM3U — queue-membership matching, LocalPlaylistStore merge, a foreign line folding out, no network leg — and done.txt lands on its own probe's completion) — 900s, and 76-fav-sync rides a thirty-fifth tail window (3s after 75's probe starts: the sync round trip is a subscription binding plus two favSyncApply passes — the first creates the bound playlist from queue-shared rows, the second folds every row out as a zero-addition stamp, one failing cid hop the only network leg — and done.txt lands on its own probe's completion) — 900s, and 77-artist-radio rides a thirty-sixth tail window (3s after 76's probe starts: the radio round trip drives playArtistRadio twice — a missing artist must refuse the takeover, the real one rolls a seed row out of the artist's own catalog rows, replaces the queue with it and mounts it on the sample's real cid, the empty pull of the radio extension the only network leg — and done.txt lands on its own probe's completion) — 900s, and 78-library-artists/albums ride a thirty-seventh tail window (3s after 77's probe starts: the browse round trip seeds a 4-row queue, pins the artistGroups/albumGroups rows pre-marker, then freezes 78-library-artists over the library sheet and swaps the albums page in as 78-library-albums after that capture — no play() call, no network leg — and done.txt lands on its own probe's completion) — 900s, and 79-multi-save rides a thirty-eighth tail window (3s after 78's probe starts: the multiselect save round trip drives addIndicesToPlaylist twice — the first append adds the three seed rows to the probe playlist in queue order, the second folds out as a zero-addition stamp, no play() call, no network leg — and done.txt lands on its own probe's completion) — 900s, and
# 80-playlist-groups/80-groups-move ride a thirty-ninth tail window (3s
# after 79's probe starts: the grouping round trip builds gA/gB/solo (1
# row each), groups gA+gB into probe 80 rock, freezes 80-playlist-groups
# over the queue sheet's trailing group block (70's bottom-crawl
# contract), then reassigns gB into probe 80 jazz as the 80-groups-move
# capture — no play() call, no network leg — and done.txt lands on its
# own probe's completion) — 900s, and
# 83-group-collapse/83-group-expand ride a forty-second tail window (3s
# after 82's probe starts: the group collapse seeds the 3-row liked queue
# (no mount leg — collapse never touches playback), deletes any probe
# list/binding/collapsed-set residue, builds gA/gB (1 row each) grouped
# into probe 83 rock/jazz, then freezes 83-group-collapse over the queue
# sheet's crawled 歌单 tail (70's materialization contract) after folding
# rock; the unfold leg restores rock's rows for the 83-group-expand
# capture — and done.txt lands on 84's probe's completion) — 900s, and
# 84-group-reorder/84-group-reorder-back ride a forty-third tail window (3s
# after 83's probe starts: the custom group order seeds the 3-row liked
# queue (no mount leg — reorder never touches playback), deletes any probe
# list/binding/order-store/collapsed-set residue, builds gA/gB (1 row each)
# grouped into probe 84 rock/jazz, then freezes 84-group-reorder over the
# queue sheet's crawled 歌单 tail (70's materialization contract) after
# moving rock up ahead of the code-point leader jazz; the move-back leg
# restores the default arrangement for the 84-group-reorder-back capture —
# and done.txt lands on 85's probe's completion) — 900s, and
# 85-description/85-description-edit ride a forty-fourth tail window (3s
# after 84's probe starts: the description seeds the 3-row liked queue (no
# mount leg — description editing never touches playback), deletes any
# probe list residue, builds probe 85 (1 row) and writes its description
# through the model, then freezes 85-description over the detail sheet's
# hero (the description renders under the playlist name); the re-present
# leg arms the description drill so onAppear raises the 编辑描述 alert
# pre-filled from the store for the 85-description-edit capture — and
# done.txt lands on its own probe's completion) — 900s, and
# 86-brightness/86-brightness-end ride a forty-fifth tail window (3s
# after 85's probe starts: the brightness probe seeds the 3-row liked
# queue (no mount leg — the indicator is mode-independent), drives one
# qualifying half-height stroke through the model (the same call the
# view's onChanged makes) so the leading indicator rides
# player.isBrightnessAdjusting for the 86-brightness capture; the
# release leg drops it for the 86-brightness-end capture, then
# teardown restores the screen brightness (simulator brightness is not
# persistent) — the single finalizer moved on to 87 per the dfef762
# contract) — 900s, and
# 87-volume/87-volume-end ride a forty-sixth tail window (3s after 86's
# probe starts: the volume probe waits for 86's restored marker (two-gate
# contract), seeds the 3-row liked queue (no mount leg — the indicator is
# mode-independent), drives one qualifying half-height stroke through the
# model (the same call the view's onChanged makes) so the trailing
# indicator rides player.isVolumeAdjusting for the 87-volume capture; the
# release leg drops it for the 87-volume-end capture, then teardown
# restores the user volume (the anchor is the drag-start volume, written
# through the same didSet path as the slider) — done.txt lands on this
# probe's completion, the single finalizer moved here from 86 per the
# dfef762 contract) — 900s, and
# 88-zoom/88-zoom-end ride a forty-seventh tail window (3s after 87's
# probe starts: the zoom probe waits for 87's restored marker (two-gate
# contract), flips to video mode (the pinch only ignites there; the
# direct mode write has no seek/rate side effects, unlike toggleMode),
# seeds the 3-row liked queue (no mount leg), drives one 2.0 magnify
# stroke through the model (the same call the view's gesture makes) so
# the stage scaleEffect rides player.videoZoom and the top-center
# indicator rides player.isVideoZooming for the 88-zoom capture; the
# release leg drops the indicator while zoom persists past the fingers
# (Bilibili semantics) for the 88-zoom-end capture, then teardown
# restores the mode (the audio didSet folds zoom to 1.0) and the queue —
# the single finalizer moved on
# to 89 per the dfef762 contract) — 900s, and
# 89-lock/89-lock-end ride a forty-eighth tail window (3s after 88's
# probe starts: the lock probe waits for 88's restored marker (two-gate
# contract), arms the fullscreen_lock_armed drill key (the
# onAppear-consumed channel the danmaku drawer drills use) and presents
# the fullscreen cover, whose onAppear consumes the drill and locks the
# session-local @State — the locked surface renders only the top-leading
# unlock button over the live picture (tap policy swallows everything,
# drawers included, per the B站 same-family order) for the 89-lock
# capture; the second presentation carries no drill so the cover comes
# up unlocked with its controls (top row with the lock button) for the
# 89-lock-end capture — the lock flag is a session-local @State, closing
# the cover discards it, so the teardown is two closes and nothing else;
# done.txt lands on this probe's completion, the single finalizer moved
# here from 88 per the dfef762 contract) — 900s, and
# 90-area/90-area-end ride a forty-ninth tail window (3s after 89's
# probe starts: the area probe waits for 89's restored marker (two-gate
# contract), seeds the t=0 danmaku stream (harnessSeedDanmaku, the 35
# net-zero contract) and drives the model's persisted setter
# setDanmakuAreaRatio(0.5) — the same entry the drawer chip taps — so
# the presented fullscreen cover renders the overlay squeezed into the
# upper half band (lanes 0-2, the bottom-fixed mode-4 comments riding
# free) for the 90-area capture; the restore leg setDanmakuAreaRatio(1.0)
# reopens all six lanes for the 90-area-end capture — the ratio is back
# at the seed state by the restore leg itself, so the teardown is one
# cover close and nothing else; the single finalizer moved on to 91
# per the dfef762 contract) — 900s, and
# 91-adjust/91-adjust-end ride a fiftieth tail window (3s after 90's
# probe starts: the adjust probe waits for 90's restored marker (two-gate
# contract), then mounts the real-cid queue via harnessSeedShuffleQueue +
# playLibraryShuffled (62's mount contract — 91's evidence is the picture
# itself, invisible on the black no-mount surface) and presents the
# fullscreen cover; the vivid leg cycles 标准→鲜艳 through the model's
# persisted setter setPictureFilter (the chip's own entry) for the
# 91-adjust capture, and the soft leg cycles 鲜艳→柔和 for the
# 91-adjust-end capture; the restore leg sets 标准 back, closes the
# cover and harnessRestoreQueue's the seed queue snapshot — the single
# finalizer moved on to 92 per the dfef762 contract) — 900s, and
# 92-scrub/92-scrub-end ride a fifty-first tail window (3s after 91's
# probe starts: the scrub probe waits for 91's restored marker (two-gate
# contract), then mounts the real-cid queue via harnessSeedShuffleQueue +
# playLibraryShuffled (62's mount contract — the bubble's 'current →
# target' text needs real elapsed/duration, the no-mount clock is
# non-finite) and arms the fullscreen_scrub_armed drill key (89's
# onAppear-consumes-the-key contract, a Double second-offset payload)
# before presenting the fullscreen cover; the bubble leg freezes
# 92-scrub over the mid-drag surface (the view-local scrubOffset is set
# on onAppear — no UI automation can hold a finger down for a capture),
# and the idle leg closes and re-presents without the key (the
# session-local flag returns to nil with the fresh presentation) for
# the 92-scrub-end capture; the restore leg closes the cover and
# harnessRestoreQueue's the seed queue snapshot — done.txt lands on this
# probe's completion, the single finalizer moved here from 91 per the
# dfef762 contract) — 900s, and
# 93-widget rides a fifty-second tail window (3s after 92's probe
# starts: the widget probe waits for 92's restored marker (two-gate
# contract), then drives the WidgetCommand.parse -> applyWidgetCommand
# chain the same way the app's onOpenURL does -- the parse leg asserts
# four representative commands through the note chain (the pure
# function is pinned in core, this leg is the smoke-visible record),
# the execute leg calls applyWidgetCommand(.openQueue) so the queue
# sheet pops (the widget transport button's own surface) and freezes
# 93-widget over it; the restore leg closes the sheet and
# harnessRestoreQueue's the seed snapshot (free-streaming contract --
# the queue and player state stay untouched, the 82 rename precedent);
# the single finalizer moved on with the chain — 94-link's probe
# owns finishSmoke now; this window stops at its restored marker) --
# 94-link rides a fifty-third tail window (3s after 93's probe
# starts: the link probe waits for 93's restored marker (two-gate
# contract), then drives the WidgetCommand.parse track-host leg and
# TrackLink.url the same way the app does -- the parse leg asserts
# the bvid round-trip, the nil cases and the share string through
# the note chain (the pure functions are pinned in core, this leg is
# the smoke-visible record), the execute leg calls
# copyTrackLink (the row-menu entry point) and asserts the
# pasteboard round-trip while the 链接已复制 toast freezes into
# 94-link over the unobstructed main surface; the restore leg is
# idempotent (pasteboard and toast are OS-level transients not app
# state; queue and player state stay untouched -- the 82 rename
# precedent); the single finalizer moved on with the chain —
# 95-frame's probe owns finishSmoke now; this window stops at its
# restored marker) --
# 95-frame rides a fifty-fourth tail window (3s after 94's probe
# starts: the frame probe waits for 94's restored marker (two-gate
# contract), then mounts the real-cid queue via harnessSeedShuffleQueue +
# playLibraryShuffled (62's mount contract — the frame capture needs a
# real item's video output, the no-mount surface has no sink) and
# presents the fullscreen cover whose onAppear primes the
# AVPlayerItemVideoOutput sink for 4s; the capture leg drives
# captureVideoFrame and hard-asserts a non-nil UIImage (nil walks the
# stdout failure channel) before freezing 95-frame over the
# FrameShareOverlay surface; the restore leg clears capturedFrame first
# (so nothing lingers into the next fullscreen presentation), closes
# the cover and harnessRestoreQueue's the seed queue snapshot — the
# single finalizer moved on with the chain — 96-remain's probe owns
# finishSmoke now; this window stops at its restored marker; fa90ceb
# removed this window's normal-path finishSmoke call (the handoff note
# had shipped without the code change, and the stale call exit(0)'d
# the app before 96's marker could surface, 48283568190) --
# 96-remain rides a fifty-fifth tail window (3s after 95's probe
# starts: the remain probe waits for 95's restored marker (two-gate
# contract, shallow anchor — no stream mount ahead of this window),
# then drives the queueRemainder parse leg through the note chain (the
# pure function is pinned in core, this leg is the smoke-visible
# record), seeds a 5-row free-streaming pane queue via
# harnessSeedIpadPane (1 playing + 4 following, the 32-queue-undo
# precedent — no mount leg, the summary is arithmetic over durations
# already in the model) and opens the queue sheet, whose remaining
# line is hard-asserted as 接下来 4 首 · 12 分钟 by the model-side
# recompute (5 rows × 181s = 724s → 12 分钟); the restore leg closes
# the sheet and harnessRestoreQueue's the seed snapshot idempotently
# (the pane queue is the only app state this probe touches) — this
# window stops at its restored marker: the dfef762 note claimed the
# finalizer moved here from 95, but 95's call was never removed until
# fa90ceb (48283568190) — 98-dedup is the sole owner --
# 97-ts rides a fifty-sixth tail window (3s after 96's probe
# starts: the ts probe waits for 96's restored marker (two-gate
# contract, shallow anchor — no stream mount ahead of this window),
# then drives the TrackLink.timeStamped shapes through the note
# chain (nil → bare link, 0.5s → floor to bare, 130 → ?t=130,
# 123.9 → floor to ?t=123; the pure function is pinned in core with
# 21 pins, this leg is the smoke-visible record) and executes
# copyTrackLink twice with pasteboard read-back hard
# assertions (timestamped clock → ?t=130, sub-second clock → bare
# link; the 复制进度链接 toast freezes over the sheet-free main
# surface, the 94-link precedent); the restore leg is the idempotent
# harnessRestoreQueue writeback only — clipboard and toast are
# OS-transient state the app does not own, and the queue/playback
# state is never touched (free-streaming contract) — this window stops
# at its restored marker (97 never owned the finalizer; the earlier
# "moved here from 96" note was narrative, not code) --
# 98-dedup rides a fifty-seventh tail window (3s after 97's probe
# starts: the dedup probe waits for 97's restored marker (two-gate
# contract, shallow anchor — no stream mount ahead of this window),
# then seeds a probe playlist with duplicate rows ([s0, s1, s0, s2, s1]
# through the store the menu action drives, real liked-queue bvids so
# the detail sheet renders titles), runs the model wrapper
# deduplicatePlaylist (store deduplicate: first occurrence wins, later
# repeats dropped, 2 rows leave) with hard assertions on the removal
# count and the refreshed mirror ([s0, s1, s2] — first-occurrence
# order preserved), then freezes 98-dedup over the harness playlist
# detail sheet whose rows are the deduped three; the restore leg
# deletes the probe playlist and harnessRestoreQueue's the seed
# snapshot idempotently (82 rename precedent — dedup never touches
# playback, the free-streaming contract) — this window stops at its
# restored marker: the single finalizer moved on to 99-homefeed's probe
# per the dfef762 contract --
# 99-homefeed/99-homefeed-back ride a fifty-eighth tail window (3s after
# 98's probe starts: the home-feed probe waits for 98's restored marker
# (two-gate contract, shallow anchor — no stream mount ahead of this
# window), then flips isPlayerPresented down to freeze 99-homefeed over
# the YTM feed surface (快乐开始 radio tiles + 最近播放/我的歌单 shelves +
# mini bar over the home tab, 5bb25db's tab-behind ZStack — the feed
# capture's pixels are the surface evidence and the diagnostics bar only
# renders in the player column, so this leg's note lands on leg B), hops
# the search tab (mini bar stays visible off-home, 511a07a's per-tab
# inset) and drives the mini-bar tap contract back — home + present —
# freezing 99-homefeed-back over the restored player column whose note
# chain records both legs; the restore leg is nothing: the presented
# player over the home tab is exactly the steady state the chain's
# earlier windows left (presentation-only contract, 82 rename precedent
# — no queue or playback state, the free-streaming contract) — the
# single finalizer moved on to 100-player-radio's probe per the
# dfef762 contract --
# 100-player-radio rides a fifty-ninth tail window (3s after 99's probe
# starts: the player-radio probe waits for 99's restored marker
# (two-gate contract, shallow anchor — no stream mount ahead of this
# window), then seeds the 3-row liked queue, kills any radio residue
# from 77's window (the fold assertion must not race the extension's
# pull) and drives startPlayerRadio: the whole queue folds down to the
# now-playing row (count=1, cursor 0, track byte-identical — no remount,
# the YTM fidelity point versus seedRadio's play(at: 0) restart) and the
# radio toggle flips on with the related tail's pull the only network
# leg, folding empty on CI (77 precedent); freezing 100-player-radio
# over the queue sheet whose sole row is the folded now-playing track;
# the restore leg turns radio off, drops the sheet and
# harnessRestoreQueue's the seed snapshot (841d3e0/93dcb50 precedent) —
# done.txt moves on to 101-comment-like's probe per the dfef762
# contract --
# 101-comment-like rides a sixtieth tail window (3s after 100's probe
# starts: the comment-like probe waits for 100's restored marker
# (two-gate contract, shallow anchor — no stream mount ahead of this
# window), then flips harnessCommentsSeeded so CommentsView.load(.first)
# skips the network and renders the two seed rows, presents the comments
# sheet over the player and fires the visible row's like through
# TestHarness.commentLikeTrigger — CI has no SESSDATA, so the
# not-logged-in guard shows the inline hint synchronously and the report
# continuation lands immediately (net-zero, no API leg); the second seed
# row carries action=1 so the already-liked fill (thumb.fill + count)
# shares the capture; freezing 101-comment-like over the comments sheet
# with the hint row on top; the restore leg drops the sheet and clears
# the seed + trigger/report registry — the single finalizer moved on to
# 102-playlist-radio's probe per the dfef762 contract --
# 102-playlist-radio rides a sixty-first tail window (3s after 101's probe
# starts: the playlist-radio probe waits for 101's restored marker
# (two-gate contract, shallow anchor — no stream mount ahead of this
# window), then seeds the 3-row liked queue whose seedFixtureLibrary side
# effect puts the row bvids into the catalog (playPlaylistRadio's pool
# only resolves rows the library knows), clears any radio-drill residue
# (the store would double-append on an existing name) and builds the
# radio-drill playlist from the queue (31 precedent — storage playlists
# untouched), then drives playPlaylistRadio: the die roll picks the seed
# from the playlist's catalog-resolvable rows (77's per-tap re-roll
# contract), the shared takeover folds the queue to that single row
# (count=1, cursor 0, seed ∈ pool) and the radio toggle flips on with
# the related tail's pull the only network leg, folding empty on CI
# (77/100 precedent); freezing 102-playlist-radio over the queue sheet
# whose sole row is the rolled now-playing track; the restore leg turns
# radio off, drops the sheet, deletes the drill playlist (delete never
# touches playback, 82 precedent) and harnessRestoreQueue's the seed
# snapshot — the single finalizer moves on to 103-comment-post's probe
# per the dfef762 contract --
# 103-comment-post rides a sixty-second tail window (3s after 102's probe
# starts: the comment-post probe waits for 102's restored marker
# (two-gate contract), flips harnessCommentsSeeded and presents the
# comments sheet (101 shape), then prefills the draft through
# TestHarness.commentPostTrigger and fires the composer's real send
# path — CI has no SESSDATA, so send's not-logged-in branch shows the
# composer hint and reports back synchronously (net-zero, no API leg,
# 101 precedent); freezing 103-comment-post over the comments sheet with
# the draft + hint input bar at the bottom; the restore leg drops the
# sheet and clears the seed + trigger/report registry — done.txt lands
# on this probe's completion, the single finalizer moved here from 102
# per the dfef762 contract --
# 104-danmaku-send rides a sixty-third tail window (3s after 103's probe
# starts: the danmaku-send probe waits for 103's restored marker
# (two-gate contract), arms the danmaku_drawer_open drill key and
# presents fullscreen — the cover's onAppear consumes the key and opens
# the drawer, 89-lock drill-channel precedent — then the input row's
# registered TestHarness.danmakuSendTrigger prefills the draft and fires
# the real send path — CI has no SESSDATA, so send's not-logged-in
# branch shows the inline hint and reports back synchronously (net-zero,
# no API leg, 101 precedent); freezing 104-danmaku-send over fullscreen
# with the drawer open at the draft + hint send row; the restore leg
# clears the drill key, closes fullscreen and clears the trigger/report
# registry — done.txt lands on this probe's completion, the single
# finalizer moved here from 103 per the dfef762 contract --
# 105-danmaku-style rides a sixty-fourth tail window (3s after 104's
# probe starts: the danmaku-style probe waits for 104's restored marker
# (two-gate contract), re-arms the drawer drill + fullscreen, then the
# trigger fires the send path with the explicit palette-red/top-mode
# pair (16646914/5) — CI has no SESSDATA, so the not-logged-in branch
# reports back synchronously (net-zero, 101 precedent); the note pins
# DanmakuPost.colorName/modeName; freezing 105-danmaku-style over
# fullscreen with the drawer open at the styled send row; the restore
# leg clears the drill key, closes fullscreen and clears the registry —
# done.txt lands on this probe's completion, the single finalizer moved
# here from 104 per the dfef762 contract -- the chain ends here --
# 106-follow-up rides a sixty-fifth tail window (3s after 105's probe
# starts: the follow-up probe waits for 105's restored marker (two-gate
# contract), seeds the test-only mid and presents the space-videos sheet
# directly via PlayerSheet.spaceVideos (no resolve network leg), then
# the follow header's registered followUpTrigger fires the real follow
# path — CI has no SESSDATA, so submitFollow's not-logged-in branch
# shows the inline hint and reports back synchronously (net-zero, 104
# precedent); freezing 106-follow-up over the sheet with the follow
# row and hint visible; the restore leg closes the sheet and clears
# the registry — done.txt lands on this probe's completion, the single
# finalizer moved here from 105 per the dfef762 contract --
# 107-danmaku-heat/-off ride a sixty-sixth tail window (3s after 106's
# probe starts: the heat probe waits for 106's restored marker (two-gate
# contract), seeds the danmaku spread (no mount leg, 34 precedent) and
# freezes 107-danmaku-heat over the main player page with the density
# strip visible; the off leg flips the persisted toggle so
# 107-danmaku-heat-off proves the switch hides the strip (78's
# one-window double-capture); the restore leg rewrites the toggle to its
# prior value and clears the seed archive net-zero — done.txt lands on
# this probe's completion, the single finalizer moved here from 106 per
# the dfef762 contract --
# 108-queue-sort rides a sixty-seventh tail window (3s after 107's probe
# starts: the queue-sort probe waits for 107's restored marker (two-gate
# contract), snapshots the pre-state, seeds the 5-row free-stream queue
# (32 precedent) and fires the queue sheet's Sort by title — the rows
# re-order codepoint-wise and the playing cursor migrates with the rows
# (the playing row lands last, pinned by the note chain); the restore
# leg writes the snapshot back and closes the sheet net-zero — done.txt
# lands on this probe's completion, the single finalizer moved here from
# 107 per the dfef762 contract, then handed on to 109 (the chain ends on
# 109's probe) --
# 109-resume-row rides a sixty-eighth tail window (3s after 108's probe
# starts: the resume-row probe waits for 108's restored marker (two-gate
# contract), snapshots the resume store (52 precedent), clears it and
# reseeds one mid-track breakpoint (no mount leg — the store is written
# directly, show-track-not-play precedent), harnessRefreshResumeShelf
# re-arms the shelf (65's revision anchor) and drops the player to freeze
# the home feed — the "上次播到 X:XX" chip on the continue-listening card
# is the surface evidence (the note bar renders on the player column
# only); the restore leg writes the store snapshot back, re-arms and
# re-presents the player net-zero — the single finalizer moved on to
# 110 per the dfef762 contract --
# 110-history-bucket rides a sixty-ninth tail window (3s after 109's
# probe starts: the probe waits for 109's restored marker (two-gate
# contract), snapshots the history store + pics + bucket key (26
# precedent), seeds queue-derived bvids at [today, -26d, -27d, -400d]
# plus the orphan snapshot row (no mount leg), captures the default
# day bucketing (five sections), then re-presents with historyBucket
# =week for the fold capture (-26/-27 collapse into one Monday-anchored
# week section) — the restore leg writes store, pics and bucket key
# back net-zero; done.txt lands on this probe's completion, the single
# finalizer moved here from 109 per the dfef762 contract --
# 111-fav-folder-picker rides a seventieth tail window (3s after 110's
# probe starts: the probe waits for 110's restored marker (two-gate
# contract), presents the library sheet → 导入收藏夹 → the picker sheet
# (model flag isFavPickerPresented). CI runs without SESSDATA so
# fetchFavFolders short-circuits to needLogin (zero network legs) and
# the picker freezes the 未登录 hint — no seeding, no store writes; the
# restore leg closes the three sheets net-zero; done.txt lands on this
# probe's completion, the single finalizer moved here from 110 per the
# dfef762 contract (chain ends).
# 112-account rides a seventy-first tail window (3s after 111's
# probe starts: the probe waits for 111's restored marker (two-gate
# contract), then sets isAccountPresented to present the account
# sheet directly; the nav leg runs under .task, CI without SESSDATA
# lands the 未登录 row (a -101 degrade) or the 10s-timeout retry
# empty state -- both deterministic surfaces; the restore leg closes
# the sheet net-zero; done.txt lands on this probe's completion, the
# single finalizer moved here from 111 per the dfef762 contract
# (chain ends).
# 113-shortcut-source rides a seventy-second tail window (3s after
# 112's probe starts: the probe waits for 112's restored marker
# (two-gate contract), then drives the bridge route's degrade
# surface in two beats -- an invalid source raw lands 「shortcut
# source unknown: vanished」 and a nonexistent playlist name lands
# 「shortcut playlist missing: no-such-113」, both deterministic
# notes written by consumeShortcutQuery; the bridge key is consumed
# (cleared) on each beat, no seeding, no store writes; done.txt
# lands on this probe's completion, the single finalizer moved here
# from 112 per the dfef762 contract (chain ends).
# 82-group-rename/82-group-merge ride a forty-first tail window (3s after
# 81's probe starts: the group rename seeds the 3-row liked queue (no
# mount leg — rename never touches playback), deletes any probe
# list/binding residue, builds gA/gB (1 row each) grouped into probe 82
# rock/jazz, then freezes 82-group-rename over the queue sheet's crawled
# 歌单 tail (70's materialization contract); the merge leg renames pop
# onto jazz for the 82-group-merge capture — and done.txt lands on its
# own probe's completion) — 900s, and
# 81-group-playback/81-group-append ride a fortieth tail window (3s after
# 80's probe starts: the group playback round trip builds gA/gB (1 row
# each), groups both into probe 81 rock, then plays the group for real —
# the takeover flattens the members in page order and starts at row 0,
# 62's real-mount precedent the only network leg — and freezes
# 81-group-playback over the queue sheet, then re-appends the same group
# as the 81-group-append capture (no second mount) — and done.txt lands
# on its
# own probe's completion) — 900s, the
# loop still
# breaks on
# done.txt, so the
# extra ceiling only costs nothing on fast runs. The same
      # contract now covers 04 (queue presented after the lyrics dismissal):
      # re-activation post-presentation breaks the sheet, so 03, 04 and 05
      # (fullscreen cover, presented after the queue dismissal) capture
      # immediately at the marker with no re-activation. The same contract
      # covers 07 (search sheet, presented after the queue closes): its
      # result list is fetched over the network right after onAppear, so a
      # re-activation would also risk tearing the sheet's surface. The same
      # contract covers 08: the enqueued checkmark row lives in that same
      # live search sheet, captured right after the enqueue verdict probe.
      # 09 joins them: the search sheet dismisses and the player starts
      # streaming the pagelist-resolved hit, all inside the capture window.
      # 10 too: the sheet reopens over the streaming player and the capture
      # freezes the fresh result list's playing row.
      # 11 joins them: the system share sheet (what the chip's ShareLink
      # opens, with the same bilibili URL) slides in over the topmost view
      # controller, and re-activating the app under presented UI tears the
      # sheet's composited surface (865df98).
      # 12 joins them: the comment sheet (chip is a Button, opened
      # programmatically after the share sheet dismisses) slides in with its
      # first reply/main page fetch in flight — same tear risk.
      # 14 joins them: the share-card sheet (ImageRenderer preview) slides in
      # after the quick-action's search sheet is dismissed — same contract.
      # 15 joins them: the Songs library sheet (topBar's books.vertical
      # button) slides in after the share-card sheet is dismissed — same
      # single-presented-layer contract.
      # 16 joins them by plainness: the player is already foreground after
      # 15's dismissal, so a re-activation would only delay the capture of
      # the restarted playhead.
      # 17 joins them by the same plainness: the toggle's in-place resolve
      # runs while the player stays foreground, and re-activating would only
      # delay the capture of the audio-only surface.
      # 18 joins them too: the history removal and its restore are in-process
      # probes on the foreground player, so re-activating would only delay
      # the capture of the removed-then-restored history list.
      # 19 joins them the same way: the seed toggle and its removal are
      # in-process probes on the foreground player; the capture freezes the
      # restored state right after the probe chain lands.
      # 20 joins them too: the seed, the radio takeover (queue + related +
      # radio on) and its net-zero restore are in-process probes on the
      # foreground player, so re-activating would only delay the capture of
      # the restored player.
      # 21 joins them the same way: the probe drives its own marker window
      # (radio kept ON across the capture — the titleBlock badge and the
      # library row tag require the radio-on surface), polls the ack and
      # then restores net-zero inside the probe body.
      # 22 joins 03's sheet contract plus 21's self-driven marker: the
      # lyrics sheet is presented with the immersive drill key planted
      # (consumed by onAppear), the probe writes its own marker so the
      # capture freezes the immersive surface, and re-activation would
      # tear the sheet's composited surface (865df98) exactly as for 03.
      # 23 joins both too: the recap sheet is presented over the
      # foreground player after the probe seeds the tally/history, the
      # probe writes its own marker so the capture freezes the seeded
      # sheet, and re-activation would tear the sheet exactly as for 03.
      # 24 joins them too: the recap share card is presented over the live
      # recap sheet (share flag flips inside the probe), the probe writes
      # its own marker so the capture freezes the rendered card, and
      # re-activation would tear the stacked sheet exactly as for 03.
      # 25 joins them too: the supermix row lives in the search sheet's
      # empty-query head (the probe seeds a like + tally from the live
      # queue), the probe writes its own marker so the capture freezes
      # the seeded sheet, and re-activation would tear the sheet exactly
      # as for 03.
      # 26 joins them the same way: the History page is presented over
      # the live library sheet (the probe seeds bucketed history from
      # the queue first), the probe writes its own marker so the capture
      # freezes the seeded page, and re-activation would tear the
      # stacked sheet exactly as for 03.
      # 27 joins them too: the search sheet is presented over the
      # foreground player after the probe saves two recent-search terms
      # into the store, the probe writes its own marker so the capture
      # freezes the 最近搜索 rows with their per-row ✕, and
      # re-activation would tear the sheet exactly as for 03.
      # 28 joins them the same way: the History page is presented over
      # the live library sheet (the probe seeds bucketed history like 26
      # and arms the query the page's onAppear reads), the probe writes
      # its own marker so the capture freezes the flat 结果 list, and
      # re-activation would tear the stacked sheet exactly as for 03.
      # 29 joins them the same way: the History page is presented over
      # the live library sheet (the probe seeds bucketed history like 28
      # and arms the query with a queue row's artist the page's onAppear
      # reads), the probe writes its own marker so the capture freezes
      # the artist-only 结果 row, and re-activation would tear the
      # stacked sheet exactly as for 03.
      # 31 joins them the same way: PlaylistDetailView is presented as
      # the harness-only detail sheet over the live harness sheet (the
      # probe seeds a playlist from the queue and plants the drill key
      # its onAppear consumes straight into 多选 with two rows checked),
      # the probe writes its own marker so the capture freezes the
      # checkmarks + batch pills, and re-activation would tear the
      # stacked sheet exactly as for 03.
      if [ "$name" != "03-lyrics" ] && [ "$name" != "04-queue" ] && [ "$name" != "05-fullscreen" ] && [ "$name" != "06-queue-filter" ] && [ "$name" != "07-search" ] && [ "$name" != "08-enqueue" ] && [ "$name" != "09-rowplay" ] && [ "$name" != "10-nowplaying" ] && [ "$name" != "11-share" ] && [ "$name" != "12-comments" ] && [ "$name" != "13-quickaction" ] && [ "$name" != "14-sharecard" ] && [ "$name" != "15-library" ] && [ "$name" != "16-restart" ] && [ "$name" != "17-videotoggle" ] && [ "$name" != "18-history-remove" ] && [ "$name" != "19-radio-seeds" ] && [ "$name" != "20-radio-start" ] && [ "$name" != "21-radio-ui" ] && [ "$name" != "22-lyrics-immersive" ] && [ "$name" != "23-recap" ] && [ "$name" != "24-recap-share" ] && [ "$name" != "25-supermix" ] && [ "$name" != "26-history-page" ] && [ "$name" != "27-search-history" ] && [ "$name" != "28-history-search" ] && [ "$name" != "29-history-artist" ] && [ "$name" != "30-scheme" ] && [ "$name" != "31-playlist-select" ] && [ "$name" != "31-ipad-split" ] && [ "$name" != "32-queue-undo" ] && [ "$name" != "33-block-artist" ] && [ "$name" != "34-danmaku-block" ] && [ "$name" != "35-danmaku-density" ] && [ "$name" != "36-danmaku-size" ] && [ "$name" != "37-danmaku-persist" ] && [ "$name" != "38-lyric-card" ] && [ "$name" != "48-danmaku-offset" ] && [ "$name" != "49-video-gravity" ] && [ "$name" != "50-backdrop" ] && [ "$name" != "51-abloop" ] && [ "$name" != "52-clear-played" ] && [ "$name" != "53-buffered-bar" ] && [ "$name" != "55-driving" ] && [ "$name" != "56-nerdstats" ] && [ "$name" != "57-captions" ] && [ "$name" != "60-library-multiselect" ] && [ "$name" != "61-multiselect-download" ] && [ "$name" != "62-shuffle-all" ] && [ "$name" != "63-dedupe" ] && [ "$name" != "64-listen-later" ] && [ "$name" != "65-fav-import" ] && [ "$name" != "66-liked-page" ] && [ "$name" != "67-alias" ] && [ "$name" != "68-cover" ] && [ "$name" != "69-merge" ] && [ "$name" != "70-pin" ] && [ "$name" != "70-unpin" ] && [ "$name" != "71-incognito" ] && [ "$name" != "71-unincognito" ] && [ "$name" != "72-select" ] && [ "$name" != "72-unselect" ] && [ "$name" != "73-dtap" ] && [ "$name" != "73-dtap-liked" ] && [ "$name" != "74-m3u" ] && [ "$name" != "75-m3u-import" ] && [ "$name" != "76-fav-sync" ] && [ "$name" != "77-artist-radio" ] && [ "$name" != "78-library-artists" ] && [ "$name" != "78-library-albums" ] && [ "$name" != "79-multi-save" ] && [ "$name" != "80-playlist-groups" ] && [ "$name" != "80-groups-move" ] && [ "$name" != "81-group-playback" ] && [ "$name" != "81-group-append" ] && [ "$name" != "82-group-rename" ] && [ "$name" != "82-group-merge" ] && [ "$name" != "83-group-collapse" ] && [ "$name" != "83-group-expand" ] && [ "$name" != "84-group-reorder" ] && [ "$name" != "84-group-reorder-back" ] && [ "$name" != "85-description" ] && [ "$name" != "85-description-edit" ] && [ "$name" != "86-brightness" ] && [ "$name" != "86-brightness-end" ] && [ "$name" != "87-volume" ] && [ "$name" != "87-volume-end" ] && [ "$name" != "88-zoom" ] && [ "$name" != "88-zoom-end" ] && [ "$name" != "89-lock" ] && [ "$name" != "89-lock-end" ] && [ "$name" != "90-area" ] && [ "$name" != "90-area-end" ] && [ "$name" != "91-adjust" ] && [ "$name" != "91-adjust-end" ] && [ "$name" != "92-scrub" ] && [ "$name" != "92-scrub-end" ] && [ "$name" != "93-widget" ] && [ "$name" != "94-link" ] && [ "$name" != "95-frame" ] && [ "$name" != "96-remain" ] && [ "$name" != "97-ts" ] && [ "$name" != "98-dedup" ] && [ "$name" != "99-homefeed" ] && [ "$name" != "99-homefeed-back" ] && [ "$name" != "100-player-radio" ] && [ "$name" != "101-comment-like" ] && [ "$name" != "102-playlist-radio" ] && [ "$name" != "103-comment-post" ] && [ "$name" != "104-danmaku-send" ] && [ "$name" != "105-danmaku-style" ] && [ "$name" != "106-follow-up" ] && [ "$name" != "107-danmaku-heat" ] && [ "$name" != "107-danmaku-heat-off" ] && [ "$name" != "108-queue-sort" ] && [ "$name" != "109-resume-row" ] && [ "$name" != "110-history-bucket" ] && [ "$name" != "110-history-bucket-week" ] && [ "$name" != "111-fav-folder-picker" ] && [ "$name" != "111-fav-folder-picker-login" ] && [ "$name" != "112-account" ] && [ "$name" != "112-account-settled" ] && [ "$name" != "113-shortcut-source" ] && [ "$name" != "113-shortcut-source-settled" ] && [ "$name" != "130-playlist-suggestion" ] && [ "$name" != "130-playlist-suggestion-addrow" ] && [ "$name" != "130-playlist-suggestion-settled" ] && [ "$name" != "131-share-deeplink" ] && [ "$name" != "131-share-deeplink-negative" ] && [ "$name" != "131-share-deeplink-restored" ] && [ "$name" != "132-share-outbound" ] && [ "$name" != "132-share-outbound-negative" ] && [ "$name" != "132-share-outbound-restored" ] && [ "$name" != "133-search-duration" ] && [ "$name" != "133-search-duration-narrow" ] && [ "$name" != "133-search-duration-restored" ] && [ "$name" != "134-search-hotlist" ] && [ "$name" != "134-search-hotlist-tap" ] && [ "$name" != "134-search-hotlist-restored" ] && [ "$name" != "135-search-region" ] && [ "$name" != "135-search-region-restored" ] && [ "$name" != "136-season-save" ] && [ "$name" != "136-season-saved-list" ] && [ "$name" != "136-season-save-restored" ] && [ "$name" != "137-season-section" ] && [ "$name" != "137-season-section-restored" ] && [ "$name" != "138-space-shelf" ] && [ "$name" != "138-space-open" ] && [ "$name" != "138-space-open-restored" ] && [ "$name" != "139-search-popular" ] && [ "$name" != "139-search-precious" ] && [ "$name" != "139-search-precious-restored" ] && [ "$name" != "140-intro-skip" ] && [ "$name" != "140-intro-skip-restored" ] && [ "$name" != "141-coin-sheet" ] && [ "$name" != "141-coin-sheet-restored" ] && [ "$name" != "142-outro-skip" ] && [ "$name" != "142-outro-skip-restored" ] && [ "$name" != "143-tags" ] && [ "$name" != "143-tags-restored" ] && [ "$name" != "144-danmaku-list" ] && [ "$name" != "144-danmaku-list-restored" ] && [ "$name" != "145-desc-stamps" ] && [ "$name" != "145-desc-stamps-restored" ] && [ "$name" != "147-voice-search" ] && [ "$name" != "147-voice-search-restored" ] && [ "$name" != "148-curated-stations" ] && [ "$name" != "148-curated-stations-restored" ] && [ "$name" != "149-cache-quota" ] && [ "$name" != "149-cache-quota-gb1" ] && [ "$name" != "150-local-import" ] && [ "$name" != "151-offsite-bv" ] && [ "$name" != "152-short-code" ] && [ "$name" != "153-speed-dial" ] && [ "$name" != "154-download-quality" ] && [ "$name" != "154-download-quality-tier" ] && [ "$name" != "155-skip-silence" ] && [ "$name" != "155-skip-silence" ] && [ "$name" != "155-skip-silence-gate" ] && [ "$name" != "156-best-match" ] && [ "$name" != "156-best-match-gate" ] && [ "$name" != "157-album-detail" ] && [ "$name" != "157-album-link" ] && [ "$name" != "158-artist-detail" ] && [ "$name" != "158-artist-link" ] && [ "$name" != "159-season-detail" ] && [ "$name" != "159-season-link" ] && [ "$name" != "161-polish-repeat" ] && [ "$name" != "161-polish-related" ] && [ "$name" != "163-about-zoom" ] && [ "$name" != "163-about-zoom-2" ] && [ "$name" != "164-library-stats" ] && [ "$name" != "165-queue-duration" ] && [ "$name" != "165-queue-duration-2" ] && [ "$name" != "166-queue-jump" ] && [ "$name" != "166-queue-jump-2" ] && [ "$name" != "167-haptics-toggle" ] && [ "$name" != "167-haptics-toggle" ] && [ "$name" != "167-haptics-toggle-2" ] && [ "$name" != "168-danmaku-sender-panel" ] && [ "$name" != "168-danmaku-sender-panel" ] && [ "$name" != "168-danmaku-sender-panel-2" ] && [ "$name" != "169-danmaku-merge" ] && [ "$name" != "169-danmaku-merge-2" ]; then
        xcrun simctl launch "$udid" "$bundle" >/dev/null 2>&1 || true
        sleep 3
      fi
      xcrun simctl io "$udid" screenshot "$mode/$name.png"
      : > "$directory/ack-$name"
    fi
  done
  [ -f "$directory/done.txt" ] && break
  sleep 1
done
# Forensics: when the app never reaches done.txt, the runner dies with a
# bare exit code and the app's own stdout (redirected into the local
# console file) never reaches the CI log. Dump its tail on that path so a
# failing probe names itself instead of leaving a silent window.
if [ ! -f "$directory/done.txt" ]; then
  echo "== done.txt never appeared; smoke-console tail =="
  tail -60 "$mode-console.txt" || true
  exit 1
fi
# done.txt exists but says FAIL, the result verdict mismatches, or any
# expected png is missing/empty: each of these exits 1 silently under
# set -e today. Name the failure and dump the console tail so a failing
# probe/verdict reports itself the way the done.txt-MISSING branch does.
if [ "$(cat "$directory/done.txt")" != PASS ]; then
  echo "== done.txt=$(cat "$directory/done.txt"); smoke-console tail =="
  tail -60 "$mode-console.txt" || true
  exit 1
fi
grep -qx 'RESULT: ALL PASS' "$directory/result.txt" || {
  echo "== result.txt verdict mismatch: $(cat "$directory/result.txt"); smoke-console tail =="
  tail -60 "$mode-console.txt" || true
  exit 1
}
missing=""
for name in $names; do
  if [ ! -s "$mode/$name.png" ]; then missing="$missing $name"; fi
done
if [ -n "$missing" ]; then
  echo "== smoke png missing/empty:$missing =="
  tail -60 "$mode-console.txt" || true
  exit 1
fi
# The app may keep the SwiftUI run loop alive after writing the evidence files.
# Evidence completion is the contract for this runner, so terminate that test-only process.
if kill -0 "$pid" 2>/dev/null; then kill "$pid" 2>/dev/null || true; fi
wait "$pid" 2>/dev/null || true
cat "$directory/result.txt"
