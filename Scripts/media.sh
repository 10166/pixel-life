#!/bin/bash
# Only native artwork and windows made by the game, never the user's desktop.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p docs/media
for image in SixEras DawnDusk Districts BaysideStories ThreeTrains NightShift Silhouettes Riverbanks TwoRoutes InOrbit Rebirth \
             Contrast Fairs Markets Platforms Portals LocalHomes Wings Sheepdogs StreetMusic Keepsakes Meetings \
             Homelands Waterfronts LocalTravel Spaceport Homecoming Coasts Crises RushHour LastLight LastLightBays Blackout; do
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
设置-7 HomelandsSettings
手册-河湾风土 RegionalGuide
灾变预警 Warning
守住河岸 Sheltered
放河灯 Lanterns
升风鲤 Koinobori
赛小帆 Regatta
手册-北门长夜 SignalGuide
余灯-前夜 GridWarning
余灯-来电 DistressCall
余灯-北门 Shelter
余灯-调频 Tuning
余灯-返程 Escort
余灯-选择 LastCharge
余灯-沿河点灯 LitWindows
余灯-向海发报 RescueBoat
余灯明信片 DawnCard
余灯-复明 Morning
余灯-年表 NightJournal
PAGES
