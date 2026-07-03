#!/usr/bin/env bash
# H2Orestart .oxt 헤드리스 전체-소스 빌드 (Eclipse/LOEclipse 불필요)
#
# 필요: JDK(javac/jar), LibreOffice(번들 UNO jar: .../program/classes/*.jar)
# 사용: bash build-oxt.sh            → dist/H2Orestart-<버전>.oxt 생성
#
# 구성:
#   - source/           전체 컴파일 (테스트 ebandal/libreoffice/comp/tests 제외, Java 8 타깃)
#   - oxt-template/     .oxt 페이로드 중 저장소 루트에 없는 것들
#       META-INF/manifest.xml, mimetype, package.components, types.rdb,
#       jar-manifest.mf(RegistrationClassName), generated-classes/(types.rdb 에서
#       IDL 생성된 ebandal.libreoffice.[X]H2Orestart — 소스가 없어 바이너리로 유지)
#   - source/ 의 비-.java 리소스(RegistrationHandler.classes 등)는 jar 에 그대로 복사
#     (컴포넌트 등록에 필수 — 누락 시 필터 미등록으로 변환이 전부 실패한다)
#   - 저장소 루트의 description.xml / registry/ / icon/ / description/ / logger.properties
set -euo pipefail
cd "$(dirname "$0")"

LO_CLASSES="${LO_CLASSES:-/usr/lib/libreoffice/program/classes}"
[ -d "$LO_CLASSES" ] || { echo "LibreOffice UNO jar 경로가 없음: $LO_CLASSES (LO_CLASSES 로 지정)"; exit 1; }

VERSION=$(grep -o '<version value="[^"]*"' description.xml | sed 's/.*"\(.*\)"/\1/')
BUILD_DIR=build-oxt
OUT_OXT="dist/H2Orestart-${VERSION}.oxt"

echo "[1/4] 컴파일 (버전 ${VERSION}, Java 8 타깃)"
rm -rf "$BUILD_DIR" && mkdir -p "$BUILD_DIR/classes"
cp -r oxt-template/generated-classes/. "$BUILD_DIR/classes/"
# jar 런타임 리소스: source/ 의 비-.java 파일 (예: RegistrationHandler.classes)
( cd source && find . -type f ! -name '*.java' -not -path './ebandal/libreoffice/comp/tests/*' \
    -exec cp --parents {} "../$BUILD_DIR/classes/" \; )
( cd source && find . -name '*.java' -not -path './ebandal/libreoffice/comp/tests/*' ) > "$BUILD_DIR/sources.txt"
( cd source && javac --release 8 -encoding UTF-8 -nowarn \
    -cp "../$BUILD_DIR/classes:$LO_CLASSES/*" \
    -d "../$BUILD_DIR/classes" @"../$BUILD_DIR/sources.txt" )

echo "[2/4] H2Orestart.jar 생성"
jar cfm "$BUILD_DIR/H2Orestart.jar" oxt-template/jar-manifest.mf -C "$BUILD_DIR/classes" .

echo "[3/4] .oxt 패키징"
STAGE="$BUILD_DIR/stage"
mkdir -p "$STAGE"
cp -r oxt-template/META-INF "$STAGE/"
cp oxt-template/mimetype oxt-template/package.components oxt-template/types.rdb "$STAGE/"
cp description.xml logger.properties "$STAGE/"
cp -r registry icon description "$STAGE/"
cp "$BUILD_DIR/H2Orestart.jar" "$STAGE/"
mkdir -p dist
rm -f "$OUT_OXT"
( cd "$STAGE" && zip -q -r -X "../../$OUT_OXT" . )

echo "[4/4] 완료: $OUT_OXT"
unzip -l "$OUT_OXT" | tail -3
