#!/bin/bash
# Only native artwork and windows made by the game, never the user's desktop.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p docs/media
for image in SixEras DawnDusk Districts BaysideStories ThreeTrains NightShift Silhouettes Riverbanks TwoRoutes InOrbit Rebirth \
             Contrast Fairs Markets Platforms Portals LocalHomes Wings Sheepdogs StreetMusic Keepsakes Meetings; do
  cp -X "build/Gallery/$image.png" "docs/media/$image.png"
done

while read -r view file; do
  cp -X "build/Preview/$view.png" "docs/media/$file.png"
done <<'PAGES'
河湾近景 Observatory
试放 Welcome
编年史 Chronicle
自动取景 Tour
手册-第一次来 Handbook
手册-留影与放映 FilmGuide
随车 TrainRide
工坊 Workshop
北门今昔 Compare
今昔明信片 Postcard
手艺簿 Album
羊毛棚 Trade
旧物图录 Archive
船灯定格 Ferry
船灯明信片 Lamp
第二次仰望 FirstStar
街头乐队 Music
少一拍的歌 Duet
PAGES
