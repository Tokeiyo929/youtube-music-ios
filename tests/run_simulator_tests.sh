#!/bin/bash
set -euo pipefail
udid=$1
mode=$2
case "$mode" in
  smoke) argument=-autoSmoke; names="01-listening 02-video 03-lyrics 04-queue 05-fullscreen 06-queue-filter 07-search 08-enqueue 09-rowplay 10-nowplaying 12-comments 13-quickaction 15-library 16-restart 17-videotoggle 18-history-remove 22-lyrics-immersive 23-recap 25-supermix 26-history-page 27-search-history 28-history-search 30-scheme 31-playlist-select 32-queue-undo 49-video-gravity 50-backdrop 51-abloop 52-clear-played 53-buffered-bar 56-nerdstats 57-captions 60-library-multiselect 61-multiselect-download 62-shuffle-all 63-dedupe 65-fav-import 66-liked-page 68-cover 69-merge 70-pin 70-unpin 72-select 72-unselect 73-dtap 73-dtap-liked 74-m3u 75-m3u-import 76-fav-sync 79-multi-save 80-playlist-groups 80-groups-move 81-group-playback 81-group-append 82-group-rename 82-group-merge 83-group-collapse 83-group-expand 84-group-reorder 84-group-reorder-back 85-description 85-description-edit 86-brightness 86-brightness-end 87-volume 87-volume-end 88-zoom 88-zoom-end 92-scrub 92-scrub-end 93-widget 94-link 96-remain 97-ts 98-dedup 99-homefeed 99-homefeed-back 101-comment-like 103-comment-post 106-follow-up 108-queue-sort 110-history-bucket 110-history-bucket-week 111-fav-folder-picker 111-fav-folder-picker-login 112-account 112-account-settled 113-shortcut-source 113-shortcut-source-settled 130-playlist-suggestion 130-playlist-suggestion-addrow 130-playlist-suggestion-settled 133-search-duration 133-search-duration-narrow 133-search-duration-restored 135-search-region 135-search-region-restored 136-season-save 136-season-saved-list 136-season-save-restored 137-season-section 137-season-section-restored 138-space-shelf 138-space-open 138-space-open-restored 143-tags 143-tags-restored 145-desc-stamps 145-desc-stamps-restored 147-voice-search 147-voice-search-restored 149-cache-quota 149-cache-quota-gb1 151-offsite-bv 152-short-code 154-download-quality 154-download-quality-tier 155-skip-silence 155-skip-silence-gate 156-best-match 156-best-match-gate 159-season-detail 159-season-link 161-polish-repeat 163-about-zoom 163-about-zoom-2 164-library-stats 165-queue-duration 165-queue-duration-2 166-queue-jump 166-queue-jump-2 167-haptics-toggle 167-haptics-toggle-2 171-audio-cellular 171-audio-cellular-2 177-qr-login 177-qr-login-settled 195-comment-space 195-comment-space-settled 196-comment-mention 196-comment-mention-settled 198-reply-thread-paging 198-reply-thread-paging-settled 198-reply-thread-paging-restored 200-detail-owner-link 200-detail-owner-link-settled 200-detail-owner-link-restored 201-playlist-move 201-playlist-move-settled 201-playlist-move-restored 202-playlist-add 202-playlist-add-settled 202-playlist-add-restored 203-history-batch-delete 203-history-batch-delete-settled 203-history-batch-delete-restored 204-queue-batch-undo 204-queue-batch-undo-settled 204-queue-batch-undo-restored 205-history-batch-like 205-history-batch-like-settled 205-history-batch-like-restored 206-queue-play-next 206-queue-play-next-settled 206-queue-play-next-restored 207-library-play-next 207-library-play-next-restored 208-staff-credits 208-staff-credits-settled 208-staff-credits-restored 209-subtitle-lang 209-subtitle-lang-2 209-subtitle-lang-restored 210-subtitle-dual 210-subtitle-dual-2 210-subtitle-dual-restored 211-library-index 211-library-index-2 211-library-index-restored 212-fav-target 212-fav-target-2 212-fav-target-restored 217-reorder 217-reorder-2 217-reorder-restored 218-favsyncs 218-favsyncs-2 218-favsyncs-restored 219-grid 219-grid-2 219-grid-restored 221-smart 221-smart-2 221-smart-restored 222-notify 222-notify-2 222-notify-restored 223-libdl 223-libdl-2 223-libdl-restored 224-orphan 224-orphan-2 224-orphan-restored 225-lyrics 225-lyrics-2 225-lyrics-restored 226-csv 226-csv-2 226-csv-restored 227-heatmap 227-heatmap-2 227-heatmap-restored 228-trend 228-trend-2 228-trend-restored 229-weekday 229-weekday-2 229-weekday-restored 230-month 230-month-2 230-month-restored 231-records 231-records-2 231-records-restored 232-overview 232-overview-2 232-overview-restored 233-firstlisten 233-firstlisten-2 233-firstlisten-restored 235-count 235-count-2 235-count-restored 236-lastlisten 236-lastlisten-2 236-lastlisten-restored 237-gap 237-gap-2 237-gap-restored 238-streak 238-streak-2 238-streak-restored 243-lowpower 243-lowpower-2 243-lowpower-restored 244-sleeptimer 244-sleeptimer-2 244-sleeptimer-restored 245-playlist-batch 245-playlist-batch-2 245-playlist-batch-3 245-playlist-batch-restored 246-remaining 246-remaining-2 246-remaining-restored 249-season-sort 249-season-sort-2 249-season-sort-restored 250-queue-move 250-queue-move-2 250-queue-move-restored 251-playlist-undo 251-playlist-undo-2 251-playlist-undo-restored 252-signout 252-signout-2 252-signout-restored 253-mixrefresh 253-mixrefresh-2 253-mixrefresh-restored 254-play-selected 254-play-selected-2 254-play-selected-restored 255-library-like 255-library-like-restored 256-selection-bar 256-selection-bar-2 256-selection-bar-restored 257-playlist-sort 257-playlist-sort-2 257-playlist-sort-restored 259-group-reset 259-group-reset-2 259-group-reset-restored 260-append-dup 260-append-dup-2 260-append-dup-restored 261-radio-source 261-radio-source-2 261-radio-source-restored 262-queue-origin 262-queue-origin-2 262-queue-origin-restored 263-queue-top 263-queue-top-2 263-queue-top-restored 264-queue-shuffle 264-queue-shuffle-2 264-queue-shuffle-restored 265-volume-mute 265-volume-mute-2 265-volume-mute-restored 266-queue-played-dim 266-queue-played-dim-2 266-queue-played-dim-restored 267-related-shelf 267-related-shelf-2 267-related-shelf-restored 268-queue-add 268-queue-add-2 268-queue-add-restored 269-queue-search-add 269-queue-search-add-2 269-queue-search-add-restored 270-history-play-all 270-history-play-all-2 270-history-play-all-restored 272-route-resume 272-route-resume-2 272-route-resume-restored 273-network-resume 273-network-resume-2 273-network-resume-restored 274-home-refresh 274-home-refresh-2 274-home-refresh-restored 275-download-queue 275-download-queue-2 275-download-queue-restored 276-history-csv 276-history-csv-2 276-history-csv-restored 277-playlist-duration 277-playlist-duration-2 277-playlist-duration-restored 278-playlist-sort-stats 278-playlist-sort-stats-2 278-playlist-sort-stats-restored 279-playlist-picker 279-playlist-picker-2 279-playlist-picker-restored 280-season-shelf-more 280-season-shelf-more-2 280-season-shelf-more-restored 281-lyrics-cache 281-lyrics-cache-2 281-lyrics-cache-restored 282-sleep-queue 282-sleep-queue-2 282-sleep-queue-restored 283-cache-meter 283-cache-meter-2 283-cache-meter-restored 284-cache-wipe 284-cache-wipe-2 284-cache-wipe-restored 285-queue-undo 285-queue-undo-2 285-queue-clearplayed 285-queue-clearplayed-2 285-queue-dedupe 285-queue-dedupe-2 285-queue-undo-restored 286-history-gate 286-history-gate-2 286-history-gate-3 286-history-gate-restored 287-playlist-delete-gate 287-playlist-delete-gate-2 287-playlist-delete-gate-3 287-playlist-delete-gate-restored 288-group-delete-gate 288-group-delete-gate-2 288-group-delete-gate-3 288-group-delete-gate-restored 289-search-history-clear-gate 289-search-history-clear-gate-2 289-search-history-clear-gate-3 289-search-history-clear-gate-restored 290-download-queue-clear-gate 290-download-queue-clear-gate-2 290-download-queue-clear-gate-3 290-download-queue-clear-gate-restored 291-download-failure-retry 291-download-failure-retry-2 291-download-failure-retry-3 291-download-failure-retry-restored 292-merge-delete-gate 292-merge-delete-gate-2 292-merge-delete-gate-3 292-merge-delete-gate-restored 293-failure-manual-clear 293-failure-manual-clear-2 293-failure-manual-clear-3 293-failure-manual-clear-restored 294-liked-batch-unlike 294-liked-batch-unlike-2 294-liked-batch-unlike-3 294-liked-batch-unlike-restored 295-cache-batch-delete 295-cache-batch-delete-2 295-cache-batch-delete-3 295-cache-batch-delete-restored 296-cache-search-sort 296-cache-search-sort-2 296-cache-search-sort-3 296-cache-search-sort-restored 297-cache-play-all 297-cache-play-all-2 297-cache-play-all-3 297-cache-play-all-restored 298-cache-persist 298-cache-persist-2 298-cache-persist-restored 299-cache-row 299-cache-row-2 299-cache-row-restored 300-hist-del 300-hist-del-2 300-hist-del-restored 301-favunsub 301-favunsub-2 301-favunsub-restored 302-shazam-clear 302-shazam-clear-2 302-shazam-clear-restored 303-dedupe-undo 303-dedupe-undo-2 303-dedupe-undo-restored 304-bili-open 304-bili-restored 305-notify 305-notify-2 305-notify-restored 306-subtitle-overlay 306-subtitle-overlay-2 306-subtitle-overlay-restored 307-comment-delete 334-stats-reset 334-stats-reset-2 334-stats-reset-restored 335-shazam-play 335-shazam-play-2 335-shazam-play-restored 336-liked-row-menu 336-liked-row-menu-2 336-liked-row-menu-restored 337-cache-row-menu 337-cache-row-menu-2 337-cache-row-menu-restored 338-search-row-menu 338-search-row-menu-2 338-search-row-menu-restored 339-library-row-menu 339-library-row-menu-2 339-library-row-menu-restored 340-playlist-row-menu 340-playlist-row-menu-2 340-playlist-row-menu-restored 341-related-row-menu 341-related-row-menu-2 341-related-row-menu-restored 342-homefeed-card-menu 342-homefeed-card-menu-2 342-homefeed-card-menu-restored 344-player-menu 344-player-menu-2 344-player-menu-restored 348-track-video 348-track-video-2 348-track-video-3 348-track-video-4 348-track-video-restored 349-queue-row-menu 349-queue-row-menu-2 349-queue-row-menu-restored 350-search-face-1 350-search-face-2 350-search-face-3 350-search-face-restored 351-download-auto-retry 351-download-auto-retry-2 351-download-auto-retry-3 351-download-auto-retry-restored 352-queue-open-locate 352-queue-open-locate-restored" ;;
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
# 3900s: the probe chain keeps growing (254-play-selected rides
# 253-mixrefresh-restored, 255-library-like rides 254's restored marker,
# 256-selection-bar rides 255's restored marker, and 257-playlist-sort
# rides 256's restored marker, 259-group-reset rides 257's restored
# marker, 260-append-dup rides 259's restored marker, 261-radio-source
# rides 260's restored marker as tail windows, and 262-queue-origin rides
# 261's restored marker),
# and
# 48909882760 proved 900s expires mid-restore with the last screenshots
# done but the restored marker and done.txt never landing.
# 5100s: 269-queue-search-add rides 268-queue-add-restored as
# the next tail window. 5400s: 270-history-play-all rides
# 269-queue-search-add-restored as the next tail window, and
# 272-route-resume rides 270-history-play-all-restored the same
# way (a light no-sheet no-network window, ~1min of chain).
# 5700s adds 300s of headroom for the 272 window. 6000s adds another
# 300s for the 273-network-resume window riding
# 272-route-resume-restored the same way. 6300s adds another 300s
# for the 274-home-refresh window riding 273-network-resume-restored
# the same way (a light no-sheet no-network window). 6600s adds
# another 300s for the 275-download-queue window riding 274's
# restored marker the same way (injected seed, zero network leg).
# 6900s adds another 300s for the 276-history-csv window riding
# 275's restored marker the same way (injected seed, fire-gate
# judged, zero network leg).
# 7200s adds another 300s for the 277-playlist-duration window riding 276 restored marker (playlist-detail sheet, save and remove via model calls, zero network leg).
# 7500s adds another 300s for the 278-playlist-sort-stats window riding 277 restored marker (playlist-detail sheet, sort picker beats judged in diagnostics, zero network leg).
# 7800s adds another 300s for the 279-playlist-picker window riding 278 restored marker (queue sheet hosts unified picker, beats judged in model state, zero network leg).
# 8400s adds another 300s for the 280-season-shelf-more window riding 279 restored marker (shelf chip mount + merge beats judged in model reports, zero network leg).
# 8700s adds another 300s for the 282-sleep-queue window riding 281 restored marker (caption beats judged in model reports, zero network leg).
# 9000s adds another 300s for the 283-cache-meter window riding 282 restored marker (seeded-file meter beats judged in model reports, zero network leg).
# 9300s adds another 300s for the 284-cache-wipe window riding 283 restored marker (confirmation-gate beats judged in model reports, zero network leg).
# 9600s adds another 300s for the 285-queue-undo window riding 284 restored marker (queue-trim beats judged in model reports, zero network leg).
# 9900s adds another 300s for the 286-history-gate window riding 285 restored marker (clear-history confirmation-gate beats judged in model reports, zero network leg).
# 10200s adds another 300s for the 287-playlist-delete-gate window riding 286 restored marker (playlist-delete confirmation-gate beats judged in model reports, zero network leg).
# 10800s adds another 300s for the 289-search-history-clear-gate window riding 288 restored marker (search-history confirmation-gate beats judged in model reports, zero network leg).
# 11100s adds another 300s for the 290-download-queue-clear-gate window riding 289 restored marker (download-queue-clear confirmation-gate beats judged in model reports, zero network leg).
done_seen=""
for ((second=0; second<11100; second++)); do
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
# tail, and to 380s at the tail's end; 30-scheme documented 400s but
# left the bound at 380 (the loop
# breaks on done.txt so it still passed), and 31-playlist-select
# finally raises it to 420s to cover both tail legs, and 32-queue-undo
# rides a third tail window (3s after 31's probe starts, +20s result
# write) that pushes the total again — 440s, and
# 49-video-gravity rides a ninth tail window (3s after 32's probe
# starts, +45s result write) — 600s, and 50-backdrop rides a twelfth tail window (3s
# after 49's probe starts, +45s result write) — 660s, and 51-abloop
# rides a thirteenth tail window (3s after 50's probe starts, +45s
# result write) — 680s, and 52-clear-played rides a fourteenth tail
# window (3s after 51's probe starts, +45s result write) — 700s, and
# 53-buffered-bar rides a fifteenth tail window (3s after 52's probe
# starts, result write on the probe's own completion — its network leg
# re-rides the 09 chain) — 760s, and 55-driving was removed with the
# driving-mode chain (the tail chain now resumes at 56), and
# 56-nerdstats rides a seventeenth tail
# window (3s after 53's probe starts: the stats sheet is a net-zero menu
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
# lands on its own probe's completion) — 880s, and 66-liked-page rides
# a twenty-fifth tail window (3s after 65's probe
# starts: the takeover mounts the real stream via the 03-lyrics route —
# one real network leg — and done.txt lands on its own probe's
# completion) — 900s, and 67-alias/216-aliases were removed with the
# alias chain (the tail chain now resumes at 68), and 68-cover rides
# a twenty-seventh tail window (3s after 66's probe starts: the cover
# set/clear
# round-trips are LocalPlaylistCoverStore writes — no network leg — and
# done.txt lands on its own probe's completion) — 900s, and 69-merge
# rides a twenty-eighth tail window (3s after 68's probe starts: the
# playlist create/merge/remove round-trips are LocalPlaylistStore
# writes — no network leg — and done.txt lands on its own probe's
# completion) — 900s, and 70-pin/70-unpin ride a twenty-ninth tail
# window (3s after 69's probe starts: the pin/unpin round-trips and the
# two probe playlists are PinnedPlaylistStore/LocalPlaylistStore writes
# — no network leg — and done.txt lands on its own probe's completion)
# — 900s, and
# 72-select/72-unselect ride a thirtieth tail window (3s after 70's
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
# completion) — 900s, and 75-m3u-import rides a thirty-fourth tail window (3s after 74's probe starts: the import round trip feeds a pure m3u text through importM3U — queue-membership matching, LocalPlaylistStore merge, a foreign line folding out, no network leg — and done.txt lands on its own probe's completion) — 900s, and 76-fav-sync rides a thirty-fifth tail window (3s after 75's probe starts: the sync round trip is a subscription binding plus two favSyncApply passes — the first creates the bound playlist from queue-shared rows, the second folds every row out as a zero-addition stamp, one failing cid hop the only network leg — and done.txt lands on its own probe's completion) — 900s, and 79-multi-save rides a thirty-eighth tail window (3s after 76's probe starts: the multiselect save round trip drives addIndicesToPlaylist twice — the first append adds the three seed rows to the probe playlist in queue order, the second folds out as a zero-addition stamp, no play() call, no network leg — and done.txt lands on its own probe's completion) — 900s, and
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
# restores the mode (the audio didSet folds zoom to 1.0) and the queue) — 900s, and
# 92-scrub/92-scrub-end ride a fifty-first tail window (3s after 88's
# probe starts: the scrub probe waits for 88's restored marker (two-gate
# contract), then mounts the real-cid queue via harnessSeedShuffleQueue +
# playLibraryShuffled (62's mount contract — the bubble's 'current →
# target' text needs real elapsed/duration, the no-mount clock is
# non-finite) and arms the TestHarness.fullscreenScrubOffset drill
# value (the onAppear-consumes contract, a Double second-offset payload)
# before presenting the fullscreen cover; the bubble leg freezes
# 92-scrub over the mid-drag surface (the view-local scrubOffset is set
# on onAppear — no UI automation can hold a finger down for a capture),
# and the idle leg closes and re-presents without the key (the
# session-local flag returns to nil with the fresh presentation) for
# the 92-scrub-end capture; the restore leg closes the cover and
# harnessRestoreQueue's the seed queue snapshot — done.txt lands on this
# probe's completion) — 900s, and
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
# this window stops at its restored marker) --
# 96-remain rides a fifty-fifth tail window (3s after 94's probe
# starts: the remain probe waits for 94's restored marker (two-gate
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
# finalizer moved here, but the predecessor's call was never removed until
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
# single finalizer moved on to 101-comment-like's probe per the
# dfef762 contract --
# 101-comment-like rides a sixtieth tail window (3s after 99's probe
# starts: the comment-like probe waits for 99's restored marker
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
# 103-comment-post's probe per the dfef762 contract --
# 103-comment-post rides a sixty-second tail window (3s after 101's probe
# starts: the comment-post probe waits for 101's restored marker
# (two-gate contract), flips harnessCommentsSeeded and presents the
# comments sheet (101 shape), then prefills the draft through
# TestHarness.commentPostTrigger and fires the composer's real send
# path — CI has no SESSDATA, so send's not-logged-in branch shows the
# composer hint and reports back synchronously (net-zero, no API leg,
# 101 precedent); freezing 103-comment-post over the comments sheet with
# the draft + hint input bar at the bottom; the restore leg drops the
# sheet and clears the seed + trigger/report registry — done.txt lands
# on this probe's completion, the single finalizer moved here from 101
# per the dfef762 contract --
# 106-follow-up rides a sixty-fifth tail window (3s after 103's probe
# starts: the follow-up probe waits for 103's restored marker (two-gate
# contract), seeds the test-only mid and presents the space-videos sheet
# directly via PlayerSheet.spaceVideos (no resolve network leg), then
# the follow header's registered followUpTrigger fires the real follow
# path — CI has no SESSDATA, so submitFollow's not-logged-in branch
# shows the inline hint and reports back synchronously (net-zero, 101
# precedent); freezing 106-follow-up over the sheet with the follow
# row and hint visible; the restore leg closes the sheet and clears
# the registry — done.txt lands on this probe's completion --
# 108-queue-sort rides a sixty-seventh tail window (3s after 106's probe
# starts: the queue-sort probe waits for 106's restored marker (two-gate
# contract), snapshots the pre-state, seeds the 5-row free-stream queue
# (32 precedent) and fires the queue sheet's Sort by title — the rows
# re-order codepoint-wise and the playing cursor migrates with the rows
# (the playing row lands last, pinned by the note chain); the restore
# leg writes the snapshot back and closes the sheet net-zero — done.txt
# lands on this probe's completion, the single finalizer handed on to
# 110 (the chain ends on 110's probe) --
# 110-history-bucket rides a sixty-ninth tail window (3s after 108's
# probe starts: the probe waits for 108's restored marker (two-gate
# contract), snapshots the history store + pics + bucket key (26
# precedent), seeds queue-derived bvids at [today, -26d, -27d, -400d]
# plus the orphan snapshot row (no mount leg), captures the default
# day bucketing (five sections), then re-presents with historyBucket
# =week for the fold capture (-26/-27 collapse into one Monday-anchored
# week section) — the restore leg writes store, pics and bucket key
# back net-zero; done.txt lands on this probe's completion, the single
# finalizer moved here from 108 per the dfef762 contract --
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
      # 12 joins them: the comment sheet (chip is a Button, opened
      # programmatically) slides in with its
      # first reply/main page fetch in flight — same tear risk.
      # 15 joins them: the Songs library sheet (topBar's books.vertical
      # button) slides in — same single-presented-layer contract.
      # 16 joins them by plainness: the player is already foreground after
      # 15's dismissal, so a re-activation would only delay the capture of
      # the restarted playhead.
      # 17 joins them by the same plainness: the toggle's in-place resolve
      # runs while the player stays foreground, and re-activating would only
      # delay the capture of the audio-only surface.
      # 18 joins them too: the history removal and its restore are in-process
      # probes on the foreground player, so re-activating would only delay
      # the capture of the removed-then-restored history list.
      # 22 joins 03's sheet contract plus the self-driven marker contract: the
      # lyrics sheet is presented with the immersive drill key planted
      # (consumed by onAppear), the probe writes its own marker so the
      # capture freezes the immersive surface, and re-activation would
      # tear the sheet's composited surface (865df98) exactly as for 03.
      # 23 joins both too: the recap sheet is presented over the
      # foreground player after the probe seeds the tally/history, the
      # probe writes its own marker so the capture freezes the seeded
      # sheet, and re-activation would tear the sheet exactly as for 03.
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
      # 31 joins them the same way: PlaylistDetailView is presented as
      # the harness-only detail sheet over the live harness sheet (the
      # probe seeds a playlist from the queue and plants the drill key
      # its onAppear consumes straight into 多选 with two rows checked),
      # the probe writes its own marker so the capture freezes the
      # checkmarks + batch pills, and re-activation would tear the
      # stacked sheet exactly as for 03.
      # Every tail window from 280 onward joins this opt-out chain
      # wholesale (run 50824353190): those names were missing here,
      # so every marker beat fired a mid-run simctl launch whose
      # re-activation replayed the self-driven chain (already-acked
      # gates instant-hit) and the churn killed late-beat captures
      # (348-4 / 348-restored audited empty). New tail windows must
      # be appended to the names list on line 6 AND to this chain.
      if [ "$name" != "03-lyrics" ] && [ "$name" != "04-queue" ] && [ "$name" != "05-fullscreen" ] && [ "$name" != "06-queue-filter" ] && [ "$name" != "07-search" ] && [ "$name" != "08-enqueue" ] && [ "$name" != "09-rowplay" ] && [ "$name" != "10-nowplaying" ] && [ "$name" != "12-comments" ] && [ "$name" != "13-quickaction" ] && [ "$name" != "15-library" ] && [ "$name" != "16-restart" ] && [ "$name" != "17-videotoggle" ] && [ "$name" != "18-history-remove" ] && [ "$name" != "22-lyrics-immersive" ] && [ "$name" != "23-recap" ] && [ "$name" != "25-supermix" ] && [ "$name" != "26-history-page" ] && [ "$name" != "27-search-history" ] && [ "$name" != "28-history-search" ] && [ "$name" != "30-scheme" ] && [ "$name" != "31-playlist-select" ] && [ "$name" != "31-ipad-split" ] && [ "$name" != "32-queue-undo" ] && [ "$name" != "49-video-gravity" ] && [ "$name" != "50-backdrop" ] && [ "$name" != "51-abloop" ] && [ "$name" != "52-clear-played" ] && [ "$name" != "53-buffered-bar" ] && [ "$name" != "55-driving" ] && [ "$name" != "56-nerdstats" ] && [ "$name" != "57-captions" ] && [ "$name" != "60-library-multiselect" ] && [ "$name" != "61-multiselect-download" ] && [ "$name" != "62-shuffle-all" ] && [ "$name" != "63-dedupe" ] && [ "$name" != "65-fav-import" ] && [ "$name" != "66-liked-page" ] && [ "$name" != "68-cover" ] && [ "$name" != "69-merge" ] && [ "$name" != "70-pin" ] && [ "$name" != "70-unpin" ] && [ "$name" != "72-select" ] && [ "$name" != "72-unselect" ] && [ "$name" != "73-dtap" ] && [ "$name" != "73-dtap-liked" ] && [ "$name" != "74-m3u" ] && [ "$name" != "75-m3u-import" ] && [ "$name" != "76-fav-sync" ] && [ "$name" != "79-multi-save" ] && [ "$name" != "80-playlist-groups" ] && [ "$name" != "80-groups-move" ] && [ "$name" != "81-group-playback" ] && [ "$name" != "81-group-append" ] && [ "$name" != "82-group-rename" ] && [ "$name" != "82-group-merge" ] && [ "$name" != "83-group-collapse" ] && [ "$name" != "83-group-expand" ] && [ "$name" != "84-group-reorder" ] && [ "$name" != "84-group-reorder-back" ] && [ "$name" != "85-description" ] && [ "$name" != "85-description-edit" ] && [ "$name" != "86-brightness" ] && [ "$name" != "86-brightness-end" ] && [ "$name" != "87-volume" ] && [ "$name" != "87-volume-end" ] && [ "$name" != "88-zoom" ] && [ "$name" != "88-zoom-end" ] && [ "$name" != "92-scrub" ] && [ "$name" != "92-scrub-end" ] && [ "$name" != "93-widget" ] && [ "$name" != "94-link" ] && [ "$name" != "96-remain" ] && [ "$name" != "97-ts" ] && [ "$name" != "98-dedup" ] && [ "$name" != "99-homefeed" ] && [ "$name" != "99-homefeed-back" ] && [ "$name" != "101-comment-like" ] && [ "$name" != "103-comment-post" ] && [ "$name" != "106-follow-up" ] && [ "$name" != "108-queue-sort" ] && [ "$name" != "110-history-bucket" ] && [ "$name" != "110-history-bucket-week" ] && [ "$name" != "111-fav-folder-picker" ] && [ "$name" != "111-fav-folder-picker-login" ] && [ "$name" != "112-account" ] && [ "$name" != "112-account-settled" ] && [ "$name" != "113-shortcut-source" ] && [ "$name" != "113-shortcut-source-settled" ] && [ "$name" != "130-playlist-suggestion" ] && [ "$name" != "130-playlist-suggestion-addrow" ] && [ "$name" != "130-playlist-suggestion-settled" ] && [ "$name" != "133-search-duration" ] && [ "$name" != "133-search-duration-narrow" ] && [ "$name" != "133-search-duration-restored" ] && [ "$name" != "135-search-region" ] && [ "$name" != "135-search-region-restored" ] && [ "$name" != "136-season-save" ] && [ "$name" != "136-season-saved-list" ] && [ "$name" != "136-season-save-restored" ] && [ "$name" != "137-season-section" ] && [ "$name" != "137-season-section-restored" ] && [ "$name" != "138-space-shelf" ] && [ "$name" != "138-space-open" ] && [ "$name" != "138-space-open-restored" ] && [ "$name" != "143-tags" ] && [ "$name" != "143-tags-restored" ] && [ "$name" != "145-desc-stamps" ] && [ "$name" != "145-desc-stamps-restored" ] && [ "$name" != "147-voice-search" ] && [ "$name" != "147-voice-search-restored" ] && [ "$name" != "149-cache-quota" ] && [ "$name" != "149-cache-quota-gb1" ] && [ "$name" != "151-offsite-bv" ] && [ "$name" != "152-short-code" ] && [ "$name" != "154-download-quality" ] && [ "$name" != "154-download-quality-tier" ] && [ "$name" != "155-skip-silence" ] && [ "$name" != "155-skip-silence" ] && [ "$name" != "155-skip-silence-gate" ] && [ "$name" != "156-best-match" ] && [ "$name" != "156-best-match-gate" ] && [ "$name" != "159-season-detail" ] && [ "$name" != "159-season-link" ] && [ "$name" != "161-polish-repeat" ] && [ "$name" != "163-about-zoom" ] && [ "$name" != "163-about-zoom-2" ] && [ "$name" != "164-library-stats" ] && [ "$name" != "165-queue-duration" ] && [ "$name" != "165-queue-duration-2" ] && [ "$name" != "166-queue-jump" ] && [ "$name" != "166-queue-jump-2" ] && [ "$name" != "167-haptics-toggle" ] && [ "$name" != "167-haptics-toggle" ] && [ "$name" != "167-haptics-toggle-2" ] && [ "$name" != "171-audio-cellular" ] && [ "$name" != "171-audio-cellular-2" ] && [ "$name" != "177-qr-login" ] && [ "$name" != "177-qr-login-settled" ] &&   [ "$name" != "195-comment-space" ] && [ "$name" != "195-comment-space-settled" ] && [ "$name" != "196-comment-mention" ] && [ "$name" != "196-comment-mention-settled" ] &&    [ "$name" != "198-reply-thread-paging" ] && [ "$name" != "198-reply-thread-paging-settled" ] && [ "$name" != "198-reply-thread-paging-restored" ] && [ "$name" != "200-detail-owner-link" ] && [ "$name" != "200-detail-owner-link-settled" ] && [ "$name" != "200-detail-owner-link-restored" ] && [ "$name" != "201-playlist-move" ] && [ "$name" != "201-playlist-move-settled" ] && [ "$name" != "201-playlist-move-restored" ] && [ "$name" != "202-playlist-add" ] && [ "$name" != "202-playlist-add-settled" ] && [ "$name" != "202-playlist-add-restored" ] && [ "$name" != "203-history-batch-delete" ] && [ "$name" != "203-history-batch-delete-settled" ] && [ "$name" != "203-history-batch-delete-restored" ] && [ "$name" != "204-queue-batch-undo" ] && [ "$name" != "204-queue-batch-undo-settled" ] && [ "$name" != "204-queue-batch-undo-restored" ] && [ "$name" != "205-history-batch-like" ] && [ "$name" != "205-history-batch-like-settled" ] && [ "$name" != "205-history-batch-like-restored" ] && [ "$name" != "206-queue-play-next" ] && [ "$name" != "206-queue-play-next-settled" ] && [ "$name" != "206-queue-play-next-restored" ] && [ "$name" != "207-library-play-next" ] && [ "$name" != "207-library-play-next-restored" ] && [ "$name" != "208-staff-credits" ] && [ "$name" != "208-staff-credits-settled" ] && [ "$name" != "208-staff-credits-restored" ] && [ "$name" != "209-subtitle-lang" ] && [ "$name" != "209-subtitle-lang-2" ] && [ "$name" != "209-subtitle-lang-restored" ] && [ "$name" != "210-subtitle-dual" ] && [ "$name" != "210-subtitle-dual-2" ] && [ "$name" != "210-subtitle-dual-restored" ] && [ "$name" != "211-library-index" ] && [ "$name" != "211-library-index-2" ] && [ "$name" != "211-library-index-restored" ] && [ "$name" != "212-fav-target" ] && [ "$name" != "212-fav-target-2" ] && [ "$name" != "212-fav-target-restored" ] && [ "$name" != "" ] && [ "$name" != "" ] && [ "$name" != "" ] && [ "$name" != "217-reorder" ] && [ "$name" != "217-reorder-2" ] && [ "$name" != "217-reorder-restored" ] && [ "$name" != "218-favsyncs" ] && [ "$name" != "218-favsyncs-2" ] && [ "$name" != "218-favsyncs-restored" ] && [ "$name" != "219-grid" ] && [ "$name" != "219-grid-2" ] && [ "$name" != "219-grid-restored" ] && [ "$name" != "221-smart" ] && [ "$name" != "221-smart-2" ] && [ "$name" != "221-smart-restored" ] && [ "$name" != "222-notify" ] && [ "$name" != "222-notify-2" ] && [ "$name" != "223-libdl" ] && [ "$name" != "223-libdl-2" ] && [ "$name" != "223-libdl-restored" ] && [ "$name" != "224-orphan" ] && [ "$name" != "224-orphan-2" ] && [ "$name" != "224-orphan-restored" ] && [ "$name" != "225-lyrics" ] && [ "$name" != "225-lyrics-2" ] && [ "$name" != "225-lyrics-restored" ] && [ "$name" != "226-csv" ] && [ "$name" != "226-csv-2" ] && [ "$name" != "226-csv-restored" ] && [ "$name" != "227-heatmap" ] && [ "$name" != "227-heatmap-2" ] && [ "$name" != "227-heatmap-restored" ] && [ "$name" != "228-trend" ] && [ "$name" != "228-trend-2" ] && [ "$name" != "228-trend-restored" ] && [ "$name" != "229-weekday" ] && [ "$name" != "229-weekday-2" ] && [ "$name" != "229-weekday-restored" ] && [ "$name" != "230-month" ] && [ "$name" != "230-month-2" ] && [ "$name" != "230-month-restored" ] && [ "$name" != "231-records" ] && [ "$name" != "231-records-2" ] && [ "$name" != "231-records-restored" ] && [ "$name" != "232-overview" ] && [ "$name" != "232-overview-2" ] && [ "$name" != "232-overview-restored" ] && [ "$name" != "233-firstlisten" ] && [ "$name" != "233-firstlisten-2" ] && [ "$name" != "233-firstlisten-restored" ] && [ "$name" != "235-count" ] && [ "$name" != "235-count-2" ] && [ "$name" != "235-count-restored" ] && [ "$name" != "236-lastlisten" ] && [ "$name" != "236-lastlisten-2" ] && [ "$name" != "236-lastlisten-restored" ] && [ "$name" != "237-gap" ] && [ "$name" != "237-gap-2" ] && [ "$name" != "237-gap-restored" ] && [ "$name" != "238-streak" ] && [ "$name" != "238-streak-2" ] && [ "$name" != "238-streak-restored" ] && [ "$name" != "243-lowpower" ] && [ "$name" != "243-lowpower-2" ] && [ "$name" != "243-lowpower-restored" ] && [ "$name" != "244-sleeptimer" ] && [ "$name" != "244-sleeptimer-2" ] && [ "$name" != "244-sleeptimer-restored" ] && [ "$name" != "245-playlist-batch" ] && [ "$name" != "245-playlist-batch-2" ] && [ "$name" != "245-playlist-batch-3" ] && [ "$name" != "245-playlist-batch-restored" ] && [ "$name" != "260-append-dup" ] && [ "$name" != "260-append-dup-2" ] && [ "$name" != "261-radio-source" ] && [ "$name" != "261-radio-source-2" ] && [ "$name" != "262-queue-origin" ] && [ "$name" != "262-queue-origin-2" ] && [ "$name" != "263-queue-top" ] && [ "$name" != "263-queue-top-2" ] && [ "$name" != "264-queue-shuffle" ] && [ "$name" != "264-queue-shuffle-2" ] && [ "$name" != "265-volume-mute" ] && [ "$name" != "265-volume-mute-2" ] && [ "$name" != "266-queue-played-dim" ] && [ "$name" != "266-queue-played-dim-2" ] && [ "$name" != "267-related-shelf" ] && [ "$name" != "267-related-shelf-2" ] && [ "$name" != "268-queue-add" ] && [ "$name" != "268-queue-add-2" ] && [ "$name" != "269-queue-search-add" ] && [ "$name" != "269-queue-search-add-2" ] && [ "$name" != "270-history-play-all" ] && [ "$name" != "270-history-play-all-2" ] && [ "$name" != "272-route-resume" ] && [ "$name" != "272-route-resume-2" ] && [ "$name" != "273-network-resume" ] && [ "$name" != "273-network-resume-2" ] && [ "$name" != "274-home-refresh" ] && [ "$name" != "274-home-refresh-2" ] && [ "$name" != "275-download-queue" ] && [ "$name" != "275-download-queue-2" ] && [ "$name" != "276-history-csv" ] && [ "$name" != "276-history-csv-2" ] && [ "$name" != "277-playlist-duration" ] && [ "$name" != "277-playlist-duration-2" ] && [ "$name" != "278-playlist-sort-stats" ] && [ "$name" != "278-playlist-sort-stats-2" ] && [ "$name" != "279-playlist-picker" ] && [ "$name" != "279-playlist-picker-2" ] && [ "$name" != "280-season-shelf-more" ] && [ "$name" != "280-season-shelf-more-2" ] && [ "$name" != "280-season-shelf-more-restored" ] && [ "$name" != "281-lyrics-cache" ] && [ "$name" != "281-lyrics-cache-2" ] && [ "$name" != "281-lyrics-cache-restored" ] && [ "$name" != "282-sleep-queue" ] && [ "$name" != "282-sleep-queue-2" ] && [ "$name" != "282-sleep-queue-restored" ] && [ "$name" != "283-cache-meter" ] && [ "$name" != "283-cache-meter-2" ] && [ "$name" != "283-cache-meter-restored" ] && [ "$name" != "284-cache-wipe" ] && [ "$name" != "284-cache-wipe-2" ] && [ "$name" != "284-cache-wipe-restored" ] && [ "$name" != "285-queue-undo" ] && [ "$name" != "285-queue-undo-2" ] && [ "$name" != "285-queue-clearplayed" ] && [ "$name" != "285-queue-clearplayed-2" ] && [ "$name" != "285-queue-dedupe" ] && [ "$name" != "285-queue-dedupe-2" ] && [ "$name" != "285-queue-undo-restored" ] && [ "$name" != "286-history-gate" ] && [ "$name" != "286-history-gate-2" ] && [ "$name" != "286-history-gate-3" ] && [ "$name" != "286-history-gate-restored" ] && [ "$name" != "287-playlist-delete-gate" ] && [ "$name" != "287-playlist-delete-gate-2" ] && [ "$name" != "287-playlist-delete-gate-3" ] && [ "$name" != "287-playlist-delete-gate-restored" ] && [ "$name" != "288-group-delete-gate" ] && [ "$name" != "288-group-delete-gate-2" ] && [ "$name" != "288-group-delete-gate-3" ] && [ "$name" != "288-group-delete-gate-restored" ] && [ "$name" != "289-search-history-clear-gate" ] && [ "$name" != "289-search-history-clear-gate-2" ] && [ "$name" != "289-search-history-clear-gate-3" ] && [ "$name" != "289-search-history-clear-gate-restored" ] && [ "$name" != "290-download-queue-clear-gate" ] && [ "$name" != "290-download-queue-clear-gate-2" ] && [ "$name" != "290-download-queue-clear-gate-3" ] && [ "$name" != "290-download-queue-clear-gate-restored" ] && [ "$name" != "291-download-failure-retry" ] && [ "$name" != "291-download-failure-retry-2" ] && [ "$name" != "291-download-failure-retry-3" ] && [ "$name" != "291-download-failure-retry-restored" ] && [ "$name" != "292-merge-delete-gate" ] && [ "$name" != "292-merge-delete-gate-2" ] && [ "$name" != "292-merge-delete-gate-3" ] && [ "$name" != "292-merge-delete-gate-restored" ] && [ "$name" != "293-failure-manual-clear" ] && [ "$name" != "293-failure-manual-clear-2" ] && [ "$name" != "293-failure-manual-clear-3" ] && [ "$name" != "293-failure-manual-clear-restored" ] && [ "$name" != "294-liked-batch-unlike" ] && [ "$name" != "294-liked-batch-unlike-2" ] && [ "$name" != "294-liked-batch-unlike-3" ] && [ "$name" != "294-liked-batch-unlike-restored" ] && [ "$name" != "295-cache-batch-delete" ] && [ "$name" != "295-cache-batch-delete-2" ] && [ "$name" != "295-cache-batch-delete-3" ] && [ "$name" != "295-cache-batch-delete-restored" ] && [ "$name" != "296-cache-search-sort" ] && [ "$name" != "296-cache-search-sort-2" ] && [ "$name" != "296-cache-search-sort-3" ] && [ "$name" != "296-cache-search-sort-restored" ] && [ "$name" != "297-cache-play-all" ] && [ "$name" != "297-cache-play-all-2" ] && [ "$name" != "297-cache-play-all-3" ] && [ "$name" != "297-cache-play-all-restored" ] && [ "$name" != "298-cache-persist" ] && [ "$name" != "298-cache-persist-2" ] && [ "$name" != "298-cache-persist-restored" ] && [ "$name" != "299-cache-row" ] && [ "$name" != "299-cache-row-2" ] && [ "$name" != "299-cache-row-restored" ] && [ "$name" != "300-hist-del" ] && [ "$name" != "300-hist-del-2" ] && [ "$name" != "300-hist-del-restored" ] && [ "$name" != "301-favunsub" ] && [ "$name" != "301-favunsub-2" ] && [ "$name" != "301-favunsub-restored" ] && [ "$name" != "302-shazam-clear" ] && [ "$name" != "302-shazam-clear-2" ] && [ "$name" != "302-shazam-clear-restored" ] && [ "$name" != "303-dedupe-undo" ] && [ "$name" != "303-dedupe-undo-2" ] && [ "$name" != "303-dedupe-undo-restored" ] && [ "$name" != "304-bili-open" ] && [ "$name" != "304-bili-restored" ] && [ "$name" != "305-notify" ] && [ "$name" != "305-notify-2" ] && [ "$name" != "305-notify-restored" ] && [ "$name" != "306-subtitle-overlay" ] && [ "$name" != "306-subtitle-overlay-2" ] && [ "$name" != "306-subtitle-overlay-restored" ] && [ "$name" != "307-comment-delete" ] && [ "$name" != "334-stats-reset" ] && [ "$name" != "334-stats-reset-2" ] && [ "$name" != "334-stats-reset-restored" ] && [ "$name" != "335-shazam-play" ] && [ "$name" != "335-shazam-play-2" ] && [ "$name" != "335-shazam-play-restored" ] && [ "$name" != "336-liked-row-menu" ] && [ "$name" != "336-liked-row-menu-2" ] && [ "$name" != "336-liked-row-menu-restored" ] && [ "$name" != "337-cache-row-menu" ] && [ "$name" != "337-cache-row-menu-2" ] && [ "$name" != "337-cache-row-menu-restored" ] && [ "$name" != "338-search-row-menu" ] && [ "$name" != "338-search-row-menu-2" ] && [ "$name" != "338-search-row-menu-restored" ] && [ "$name" != "339-library-row-menu" ] && [ "$name" != "339-library-row-menu-2" ] && [ "$name" != "339-library-row-menu-restored" ] && [ "$name" != "340-playlist-row-menu" ] && [ "$name" != "340-playlist-row-menu-2" ] && [ "$name" != "340-playlist-row-menu-restored" ] && [ "$name" != "341-related-row-menu" ] && [ "$name" != "341-related-row-menu-2" ] && [ "$name" != "341-related-row-menu-restored" ] && [ "$name" != "342-homefeed-card-menu" ] && [ "$name" != "342-homefeed-card-menu-2" ] && [ "$name" != "342-homefeed-card-menu-restored" ] && [ "$name" != "344-player-menu" ] && [ "$name" != "344-player-menu-2" ] && [ "$name" != "344-player-menu-restored" ] && [ "$name" != "348-track-video" ] && [ "$name" != "348-track-video-2" ] && [ "$name" != "348-track-video-3" ] && [ "$name" != "348-track-video-4" ] && [ "$name" != "348-track-video-restored" ] && [ "$name" != "349-queue-row-menu" ] && [ "$name" != "349-queue-row-menu-2" ] && [ "$name" != "349-queue-row-menu-restored" ] && [ "$name" != "350-search-face-1" ] && [ "$name" != "350-search-face-2" ] && [ "$name" != "350-search-face-3" ] && [ "$name" != "350-search-face-restored" ] && [ "$name" != "351-download-auto-retry" ] && [ "$name" != "351-download-auto-retry-2" ] && [ "$name" != "351-download-auto-retry-3" ] && [ "$name" != "351-download-auto-retry-restored" ] && [ "$name" != "352-queue-open-locate" ] && [ "$name" != "352-queue-open-locate-restored" ]; then
        xcrun simctl launch "$udid" "$bundle" >/dev/null 2>&1 || true
        sleep 3
      fi
      # Ack only after the png actually lands on disk. Run 50205936107:
      # simctl exited 0 without writing smoke/255-library-like.png, so
      # exit-code gating cannot see the failure and the ack fired anyway.
      # A missing/empty png keeps the ack unwritten: this loop retries on
      # the next second and the app-side waitForAck fail-opens after 60s
      # if it never lands, while the final audit still names the window.
      xcrun simctl io "$udid" screenshot "$mode/$name.png" || true
      if [ -s "$mode/$name.png" ]; then
        : > "$directory/ack-$name"
      fi
    fi
  done
  # Run 50790918928: breaking the moment done.txt exists lets the pass
  # in flight race past markers that land mid-pass (303-dedupe-undo-
  # restored / 307-comment-delete appeared after that pass had visited
  # their names; every later chain marker was still shot in the same
  # pass, so only these two pngs went missing). finishSmoke writes
  # done.txt only after every probe's marker exists, so one more full
  # pass started after done.txt is guaranteed to capture them all:
  # break only on a pass that began with done.txt already on disk.
  if [ "$done_seen" = y ]; then break; fi
  [ -f "$directory/done.txt" ] && done_seen=y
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
