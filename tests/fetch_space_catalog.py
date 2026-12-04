"""Fetch every video of one Bilibili uploader and emit catalog seed SQL.

Usage: python -I tests/fetch_space_catalog.py <mid> <out.sql>
Writes INSERT ... ON CONFLICT (bvid) DO UPDATE rows matching the embedded
seed in MyFood myfood-worker/src/worker.js (music_tracks table).

The space search endpoint requires wbi signing (-799 otherwise); view and
player/v2 accept plain requests with a browser UA (unknown UAs get 781).
"""

import hashlib
import json
import sys
import time
import urllib.parse
import urllib.request

MIXIN_KEY_ENC_TAB = [
    46, 47, 18, 2, 53, 8, 23, 32, 15, 50, 10, 31, 58, 3, 45, 35, 27, 43, 5, 49,
    33, 9, 42, 19, 29, 28, 14, 39, 12, 38, 41, 13, 37, 48, 7, 16, 24, 55, 40,
    61, 26, 17, 0, 1, 60, 51, 30, 4, 22, 25, 54, 21, 56, 59, 6, 63, 57, 62,
    11, 36, 20, 34, 44, 52,
]
UA = ("Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 "
      "(KHTML, like Gecko) Chrome/120.0 Safari/537.36")

# The space search endpoint runs risk control (code -352) unless the request
# carries the page's fingerprint telemetry: renderer/dm_img strings plus the
# device/locale JSON the SPA sends. Values are static from one page visit.
FINGERPRINT = {
    "dm_cover_img_str": "QU5HTEUgKE5WSURJQSwgTlZJRElBIEdlRm9yY2UgR1RYIDEwNTAgVGkgKDB4MDAwMDFDODIpIERpcmVjdDNEMTEgdnNfNV8wIHBzXzVfMCwgRDNEMTEpR29vZ2xlIEluYy4gKE5WSURJQS",
    "dm_img_inter": '{"ds":[],"wh":[4246,4482,82],"of":[290,580,290]}',
    "dm_img_list": "[]",
    "dm_img_str": "V2ViR0wgMS4wIChPcGVuR0wgRVMgMi4wIENocm9taXVtKQ",
    "web_location": "333.1387",
    "x-bili-device-req-json": '{"platform":"web","device":"pc","spmid":"333.1387","mobi_app":"web_cn"}',
    "x-bili-locale-json": '{"c_locale":{"language":"zh","script":"Hans"},"always_translate":false}',
}


COOKIE = ""


def get(url, referer, retries=3):
    request = urllib.request.Request(url, headers={
        "User-Agent": UA,
        "Referer": referer,
        "Cookie": COOKIE,
    })
    for attempt in range(retries):
        try:
            with urllib.request.urlopen(request, timeout=15) as response:
                return json.loads(response.read().decode("utf-8"))
        except urllib.error.HTTPError as error:
            # 412 is the WAF blocking the client between risk-control windows;
            # back off, rotate the buvid pair, and try again.
            if error.code == 412 and attempt < retries - 1:
                wait = 20 * (attempt + 1)
                print(f"412 blocked, backing off {wait}s", flush=True)
                time.sleep(wait)
                issue_buvid()
                request = urllib.request.Request(url, headers={
                    "User-Agent": UA,
                    "Referer": referer,
                    "Cookie": COOKIE,
                })
                continue
            raise
    raise RuntimeError("unreachable")


def issue_buvid():
    global COOKIE
    # Real buvids (a fabricated one trips risk control, -352): the finger
    # endpoint issues a device identity pair without login. Rotating a fresh
    # pair per search page resets the per-device risk counter that 412s the
    # second consecutive space search request.
    spi = get("https://api.bilibili.com/x/frontend/finger/spi", "https://www.bilibili.com/")
    COOKIE = f"buvid3={spi['data']['b_3']}; buvid4={spi['data']['b_4']}"


def wbi_keys():
    payload = get("https://api.bilibili.com/x/web-interface/nav", "https://www.bilibili.com/")
    image = payload["data"]["wbi_img"]
    return image["img_url"].rsplit("/", 1)[1].split(".")[0], image["sub_url"].rsplit("/", 1)[1].split(".")[0]


def signed_params(params, img_key, sub_key):
    concat = img_key + sub_key
    mixin = "".join(concat[i] for i in MIXIN_KEY_ENC_TAB)[:32]
    params = {**params, "wts": int(time.time())}
    params = {k: "".join(c for c in str(v) if c not in "!'()*") for k, v in sorted(params.items())}
    query = urllib.parse.urlencode(params)
    params["w_rid"] = hashlib.md5((query + mixin).encode()).hexdigest()
    return params


def sql_string(value):
    return "'" + value.replace("\\", "\\\\").replace("'", "''").replace("\n", "\\n") + "'"


def classify_version(title):
    """Release form for the version column: cover=翻唱, live=现场版,
    remix=DJ/重制版, mv=官方MV (default). Cover outranks live so a
    翻唱现场 still lands on cover."""
    text = title.lower()
    if "remix" in text or "dj" in text:
        return "remix"
    if "cover" in text or "翻唱" in title:
        return "cover"
    if any(k in text for k in ("live", "showcase", "performance", "concert", "gala")) or "现场" in title:
        return "live"
    return "mv"


def lyric_lines(subtitle):
    lines = []
    for item in subtitle:
        start = float(item.get("from", 0.0))
        minutes, seconds = divmod(int(start), 60)
        stamp = f"{minutes:02d}:{seconds:02d}.{int((start - int(start)) * 100):02d}"
        lines.append(f"[{stamp}]{item.get('content', '')}")
    return lines


def main():
    global COOKIE
    mid, out_path = sys.argv[1], sys.argv[2]
    issue_buvid()
    img_key, sub_key = wbi_keys()
    print(f"wbi keys ok", flush=True)

    videos = []
    page = 1
    while True:
        params = signed_params({"mid": mid, "pn": page, "ps": 30, "order": "pubdate", **FINGERPRINT},
                               img_key, sub_key)
        payload = get("https://api.bilibili.com/x/space/wbi/arc/search?" + urllib.parse.urlencode(params),
                      f"https://space.bilibili.com/{mid}")
        if payload.get("code") != 0:
            raise SystemExit(f"search page {page} failed: {payload}")
        archives = payload["data"]["list"]["vlist"]
        videos.extend(archives)
        total = payload["data"]["page"]["count"]
        print(f"page {page}: +{len(archives)} (total {len(videos)}/{total})", flush=True)
        if len(videos) >= total or not archives:
            break
        page += 1
        # One search request per buvid pair per risk window: a fresh pair plus
        # a gap keeps the space endpoint from answering 412 to the next page.
        issue_buvid()
        time.sleep(10)

    rows = []
    for video in videos:
        time.sleep(1.0)
        view = get("https://api.bilibili.com/x/web-interface/view?bvid=" + video["bvid"],
                   "https://www.bilibili.com/")
        if view.get("code") != 0:
            print(f"skip {video['bvid']}: view {view.get('code')} {view.get('message')}", flush=True)
            continue
        data = view["data"]
        bvid, cid, title = data["bvid"], data["cid"], data["title"]
        artist, album = data["owner"]["name"], data.get("tname", "")
        cover, duration = data["pic"], data.get("duration", 0)
        lyrics = ""
        player = get(f"https://api.bilibili.com/x/player/v2?bvid={bvid}&cid={cid}",
                     f"https://www.bilibili.com/video/{bvid}")
        subtitles = ((player.get("data") or {}).get("subtitle") or {}).get("subtitles") or []
        lyric_lines_text = []
        if subtitles and subtitles[0].get("subtitle_url"):
            subtitle = get("https:" + subtitles[0]["subtitle_url"], f"https://www.bilibili.com/video/{bvid}")
            lyric_lines_text = lyric_lines(subtitle.get("body") or [])
            if lyric_lines_text:
                lyrics = "\n".join(lyric_lines_text)
        rows.append({
            "title": title, "artist": artist, "album": album,
            "bilibili_url": f"https://www.bilibili.com/video/{bvid}",
            "bvid": bvid, "cid": cid, "cover_url": cover,
            "subtitle_url": f"https://api.bilibili.com/x/player/v2?bvid={bvid}&cid={cid}",
            "lyrics_text": lyrics, "duration_seconds": duration,
            "version": classify_version(title),
        })
        print(f"{bvid} {title[:40]} cid={cid} lyrics={len(lyric_lines_text)}行", flush=True)

    values = ",\n".join(
        "(" + ", ".join([
            sql_string(row["title"]), sql_string(row["artist"]), sql_string(row["album"]),
            sql_string(row["bilibili_url"]), sql_string(row["bvid"]), str(row["cid"]),
            sql_string(row["cover_url"]), sql_string(row["subtitle_url"]),
            sql_string(row["lyrics_text"]), str(row["duration_seconds"]),
            sql_string(row["version"]),
        ]) + ")"
        for row in rows
    )
    statement = (
        "INSERT INTO music_tracks (title, artist, album, bilibili_url, bvid, cid, cover_url, "
        "subtitle_url, lyrics_text, duration_seconds, version) VALUES\n" + values +
        " ON CONFLICT (bvid) DO UPDATE SET title = EXCLUDED.title, artist = EXCLUDED.artist, "
        "album = EXCLUDED.album, cover_url = EXCLUDED.cover_url, subtitle_url = EXCLUDED.subtitle_url, "
        "lyrics_text = EXCLUDED.lyrics_text, duration_seconds = EXCLUDED.duration_seconds, version = EXCLUDED.version;"
    )
    with open(out_path, "w", encoding="utf-8", newline="\n") as out:
        out.write(statement + "\n")
    print(f"wrote {len(rows)} rows to {out_path}", flush=True)


if __name__ == "__main__":
    main()
