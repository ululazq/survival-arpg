#!/usr/bin/env bash
# Downloads the CC0 KayKit models used by render_sprites.gd. Usage: get_assets.sh <folder>
set -euo pipefail
mkdir -p "$1" && cd "$1"
raw=https://raw.githubusercontent.com/KayKit-Game-Assets
adv=$raw/KayKit-Character-Pack-Adventures-1.0/672074b73ba276876a19e8816ecdc5241817ab47/addons/kaykit_character_pack_adventures/Characters/gltf
ske=$raw/KayKit-Character-Pack-Skeletons-1.0/15b62b9bad122f72926c10fb14d622c73819fa54/addons/kaykit_character_pack_skeletons/Characters/gltf
dun=KayKit-Game-Assets/KayKit-Dungeon-Remastered-1.0
hal=KayKit-Game-Assets/KayKit-Halloween-Bits-1.0
get() { curl -fsSL --retry 3 -o "$2" "$1"; }
for n in Barbarian Knight Mage Rogue Rogue_Hooded; do get "$adv/$n.glb" "$n.glb"; done
for n in Mage Minion Rogue Warrior; do get "$ske/Skeleton_$n.glb" "Skeleton_$n.glb"; done
clone() { git init -q "$2"; git -C "$2" fetch -q --depth 1 "https://github.com/$1" "$3"; git -C "$2" checkout -q FETCH_HEAD; }
clone $dun dungeon b0ca9bd96a8072ab36a3a5464f00ed1e06a16d07
clone $hal halloween 6dc69bf6b2fa766a985754f35ec6a0324090e6c6
# Same path in both packs apart from the addon folder name.
ln -s "$(dirname "$(find dungeon -name floor_tile_large.gltf.glb | head -1)")" floors
ln -s "$(dirname "$(find halloween -name gravestone.gltf | head -1)")" props
