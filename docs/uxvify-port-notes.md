# `uxvify` 감사 및 선별 이식 기록

이 문서는 Retrine 포크 패치 `uxvify` (`v0.2127-beta.1`)의 전체 변경 사항을 감사한 결과와, Retrine `main`에 이미 반영된 항목·선별 이식 항목·보류 및 미이식 항목을 정리한 기준 문서입니다. 특히 이번에 이식하지 않은 항목의 파일 목록, 규모, 동작 방식, 보류 사유와 향후 재검토 조건을 보존해 추후 논의 시 참고할 수 있도록 기록합니다.

## 1. 출처 및 크레딧

| 항목 | 내용 |
|---|---|
| 원본 프로젝트 | `uxvify - v0.2127-beta.1` |
| 제작자 | `.uxvi` |
| 출처 | Retrine Discord `#themes-presets` |
| 라이선스 | GNU GPL v3.0 (Retrine과 동일) |
| 이식 승인 | 제작자 `.uxvi`로부터 Retrine 선별 이식 승인 확보 |
| 기준 베이스 | Retrine `v1.0.5-beta.10` (`2d70506077bec5b2360d8cdeea61d722cbd9f11e`, 약칭 `2d705060`) |
| 전체 패치 규모 | `Music.patch` 기준 총 **338개 파일**, **+24,257 / -1,484줄** (신규 81 · 수정 256 · 삭제 1) |

함께 배포된 `build.sh`는 `v1.0.5-beta.10` (`2d705060`) 또는 최신 베타 태그에 `Music.patch`를 적용한 뒤 `make release`로 IPA를 생성하고, 컴파일된 `spotifyglass.dylib`에 주요 심볼·문자열 마커(`SGAppleMusicLook`, `SGROwnPage`, `SGRDiscoverFeed`, `SGAudioQualityChoice`, `Search all settings` 등)가 포함되었는지 검증하는 빌드 스크립트입니다.

---

## 2. Retrine `main`에 이미 반영·중복된 항목

`v1.0.5-beta.10` (`2d705060`) 이후 Retrine `main`에서 독립적으로 구현·안정화되었거나 동일한 목적을 이미 충족하는 기능은 `uxvify` 구현을 그대로 가져오지 않습니다.

| 기능 영역 | Retrine `main` 현황 (참고 커밋) | `uxvify` 패치 내 대응 파일 | 비고 |
|---|---|---|---|
| 통합 사운드 시트 (`PlayerSound`) | 재설계 플레이어 하단 바 사운드 버튼, 속도·효과/이퀄라이저 통합 다크 시트, 곡별 단일 토글, 15밴드 EQ 반영 (`130620c4a`, `tweak/Sources/Redesigned/Player/PlayerSound.m`) | `tweak/Sources/Redesigned/Player/PlayerSound.m` (+816) | 기능 중복. `main` 구현은 백업·AutoEq 소유권·12개 언어 현지화·하네스를 포함. |
| 보관함 카테고리 카드·툴바 | 유리 그룹 카테고리 카드, 우측 상단 캡슐 툴바, 하단 최근 추가됨 헤더, 재생 중 곡 커버 동적 틴트 반영 (`9dc7d531a`, `04cc6f853`, `LibraryCategoryCard.m`, `LibraryHeader.x`, `LibraryPlayingColour.x`) | `tweak/Sources/Redesigned/Library/LibraryCategories.x` (+677), `LibraryHeader.x` (+126/-7), `LibraryMenu.m` (+186/-13) | 기능 중복. `main`은 기존 4종 레이아웃·폴더 헤더·싱글 필터·실기기 EncoreButton 숨김 보강까지 반영. |
| 홈 My Mix·탐색 카드 개편 | 홈 상단 My Mix 오디오 파형 히어로(`HomeMyMixHero.m`) 및 탐색 카드·캐러셀·필터 칩·분위기 타일 개편(`ExploreBrowse.m`, `ExploreCarouselView.m`, `ExploreExperienceView.m`, `ExploreModel.m`) 반영 (`3a4f916d3`, `bb062a4a0`, `4651249a2`) | `tweak/Sources/Redesigned/Home/HomeMix.m` (+258), `tweak/Sources/Redesigned/Explore/*` (6개 파일, +1,820) | 홈 히어로와 탐색 카드 UI는 `main`에서 이미 개편 완료. `Explore/` 데이터 파이프라인은 5차 `Discover` 이식 시 중복 정리 대상. |
| 하단 탭 바 아트워크 틴트 | 재생 중 곡 아트워크 색상 기반 하단 탭 바 유리 틴트(`SGRKeyTabTintArtwork`, `BarTint.h`, `SGRPlayingColour.m`) 반영 (`efb51c392`) | `tweak/Sources/Redesigned/Navbar/TabBar.x` (+120/-43) 등 탭 바 색상·페이드 보정 | 패치의 `TabBar.x`는 페이지·Discover 색상 페이드 중심이며, 재생 중 곡 아트워크 유리 틴트·라이트/다크 대비·1초 전환 버퍼·백업 호환은 `main`에 이미 독립 구현됨. |
| 헤더 커버 블러·대비 통일 | 앨범·아티스트·플레이리스트 헤더 점진적 블러(`SGRHeroBlur`, `SGRHeroVeil.m`)와 대비 튜닝 통일 (`2dc442659`) | `ArtistHeader.x` (+40/-8), `PlaylistHeader.x` (+19/-1) 등 헤더 레이아웃·컨트롤 조정 (`AlbumHeader.x`는 패치 미포함) | 패치의 헤더 수정은 컨트롤·레이아웃·스크롤 조정 중심이며, 공유 점진적 커버 블러와 대비 통일은 `main`에서 `SGRHeroBlur`로 이미 완료됨. |

---

## 3. 선별 이식 진행 항목 (1~5차)

Retrine의 기존 아키텍처·현지화 규칙·테마 호환성을 해치지 않으면서 사용자 가치가 높은 기능은 5단계로 나누어 선별 이식을 진행합니다.

| 차수 | 주제 | 패치 내 참고 대상 (줄 수) | 요약 |
|---|---|---|---|
| **1차** | iOS 17 이하 레거시 글래스·탭바·프로필 헤더 보완 + `Licenses.m` 크레딧 | `tweak/Sources/Core/SGLegacyGlass.m` (+28/-10)<br>`tweak/Sources/Redesigned/Navbar/TabBarLegacy.x` (+28/-7)<br>`tweak/Sources/Redesigned/Navbar/TabBar.x` (+120/-43)<br>`tweak/Sources/Redesigned/Navbar/TabBarMinimize.x` (+40/-1)<br>`tweak/Sources/Redesigned/Profile/ProfileHeader.x` (+82/-2)<br>(`tweak/Sources/App/About/Licenses.m` 크레딧 추가) | 컬렉션/테이블 셀 내부 레거시 글래스 평면화(`_flat`), 레거시 탭바 애니메이션·폭 계산 정리, 프로필 상단 뒤로가기 배치 및 잔상 보정, `Licenses.m`에 `.uxvi` / `uxvify` GNU GPL v3.0 크레딧 반영. |
| **2차** | 3D 궤도(Orbit) 오디오 DSP (`SGDSPOrbit`) | `tweak/Sources/Shared/AudioEffects/SGDSPOrbit.h` (+11)<br>`tweak/Sources/Shared/AudioEffects/SGDSPOrbit.m` (+76)<br>`tweak/Sources/Shared/AudioEffects/AudioEffects.x` (+3/-0) | `spotifyglass.orbit` / `spotifyglass.orbit.seconds` 기반으로 좌우 정위가 주기적으로 회전하는 3D 궤도 공간 음향 DSP 추가. |
| **3차** | 스트리밍 음질 선택 유지·비트레이트 표기 | `tweak/Sources/Shared/Lossless/LosslessQuality.{h,x}` (+61/-0)<br>`tweak/Sources/Shared/Player/AudioQuality.{h,x}` (+294/-37)<br>`tweak/Sources/Redesigned/Player/PlayerQuality.h` (+2/-0)<br>`tweak/Sources/Redesigned/Player/PlayerQualityMenu.x` (+70/-1) | 선택한 스트리밍 음질 수준(`spotifyglass.player.audioQuality.level`, `SGHoldStreamQuality`) 유지, `SGAudioQualityChoice`/`SGAudioQualityBadge` 기반 추정 비트레이트 표기(`≈160 kbps`, `≈320 kbps` 등) 및 플레이어 음질 메뉴 연동. |
| **4차** | 단독 UI·편의 기능 5종 | `tweak/Sources/Redesigned/NowPlayingBar/BarFluid.{h,m}` (+341)<br>`tweak/Sources/Redesigned/Pages/SongWash.{h,x}` (+170)<br>`tweak/Sources/Redesigned/Artist/ArtistAboutSheet.x` (+259)<br>`tweak/Sources/App/ModSettings.x` (+453/-322) · `SGSettingsSearch.m` (+40/-3)<br>`tweak/Sources/Redesigned/Radio/RadioMusic.{h,m}` (+618) | 미니 플레이어 유체 커버 배경(`BarFluid`), 재생 곡 색상 페이지 워시(`SongWash`), 아티스트 소개 시트(`ArtistAboutSheet`), 전체 설정 통합 검색(`Search all settings`), 라디오 스테이션 선반·페이지(`RadioMusic`). |
| **5차** | Discover 세로 스와이프 미리듣기 탭 | `tweak/Sources/Redesigned/Discover/*` (9개 파일, +2,275)<br>`tweak/Sources/Redesigned/Explore/*` (6개 파일, +1,820) | 홈과 보관함 사이에서 곡 미리듣기·싱크 가사·자동 스크롤·관심 없음/아티스트 제외를 지원하는 세로 스와이프 피드(`DiscoverCard`, `DiscoverFeed`, `DiscoverLine`, `DiscoverPage`, `DiscoverPreview`). `Explore/`는 기존 `main` 탐색 모듈과 중복을 정리해 필요한 공급 계층만 선별 연동. |

---

## 4. 보류·미이식 항목 상세 기록

아래 5개 범주는 유지보수 부담, 기존 Retrine 모듈과의 전면 충돌, 전역 UIKit 훅으로 인한 성능·안정성 리스크, 또는 제품 정책·현지화 원칙 위반으로 인해 이번 이식에서 제외했습니다.

### 요약 표

| 범주 | 패치 내 규모 | 핵심 보류 사유 | 재검토 여부 |
|---|---|---|---|
| 4.1 자체 페이지 덮어쓰기 (`Own/`) | 19개 파일, +7,988/-0줄 | 약 8,000줄 규모 독자 UI 트리, 전역 내비게이션 가로채기, 기존 `Redesigned/` 전면 충돌 | 전체 채택 불가 (단독 소기능만 재설계 검토) |
| 4.2 Spotify 설정·계정 미러링 | 12개 파일, +2,645/-0줄 | 비공개 Swift 클래스·뷰 트리 런타임 스크래핑 결합, 버전·로케일 변화 취약 | 스크래핑 없는 계약 기반으로만 재검토 |
| 4.3 Apple Music / Mix 프리셋 및 오버라이드 | 21개 파일, +1,800/-0줄 | `+load` 강제 설정 변경, 84개(+조건부 1개) 키 일괄 덮어쓰기, 파일프라이빗 클래스 의존, `main` 중복 | 정식 프리셋 체계와 호환 시 개별 요소만 재평가 |
| 4.4 전역 UIKit 애니메이션 훅 | 3개 파일, +305/-0줄 | `UICollectionView`/`UITableView`/`UIImageView`/`UIControl`/`UIButton` 전역 훅 오버헤드·충돌 위험 | Retrine 소유 뷰 한정 + 실기기 프로파일링 전제 |
| 4.5 기존 기능 제거·리브랜딩·비현지화 예외 | 4개 대표 파일 (+164/-82) 및 `uxvify` 참조 110개 파일 (수정 90 · 신규 20) | 기존 사용자 기능 강제 제거, `uxvify` 리브랜딩, 12개 언어 현지화 규칙 우회 | 영구 제외 |

---

### 4.1 자체 페이지 덮어쓰기 (`tweak/Sources/Redesigned/Own/`)

- **규모:** 신규 19개 파일, **+7,988 / -0줄**
- **설정 키:** `spotifyglass.redesign.own` (`SGROwnOn()`), `spotifyglass.redesign.own.genres`, `spotifyglass.redesign.own.playlistSort`, `spotifyglass.redesign.own.searched`, `spotifyglass.redesign.home.dropped` 및 `uxvify.*` 내부 키 다수

| 파일 | 줄 수 | 주요 심볼 및 역할 |
|---|---|---|
| `tweak/Sources/Redesigned/Own/OwnAccount.m` | +374 | `SGROwnAccountController`, `SGROwnAccountCard`, `SGROwnAccountRow`, `SGROwnBadge` — 자체 계정·프로필 시트 UI |
| `tweak/Sources/Redesigned/Own/OwnCode.m` | +236 | `SGROwnCodeController` — `scannables.scdn.co`에서 Spotify 코드 PNG를 받아 표시 |
| `tweak/Sources/Redesigned/Own/OwnCover.x` | +238 | `%hook UIWindow`, `%hook UIViewController`, `%hook SPNavigationController` — Spotify 페이지 위에 `SGROwnPage`를 덮고 터치·푸시·프레젠트 가로채기 |
| `tweak/Sources/Redesigned/Own/OwnData.h` | +27 | 자체 페이지 데이터 조회 공용 인터페이스 (`SGROwnRead`, `SGROwnFill`, `SGROwnSaved`, `SGROwnPlaylists`) |
| `tweak/Sources/Redesigned/Own/OwnData.m` | +519 | 프로토버퍼 속성 파싱, 보관함·플레이리스트·유저 데이터 캐시 및 `i.scdn.co` / `mosaic.scdn.co` 이미지 조합 |
| `tweak/Sources/Redesigned/Own/OwnEdit.m` | +68 | `Profile_CommonImpl.EditProfileViewController`에 자체 프로필 사진 뷰 삽입 |
| `tweak/Sources/Redesigned/Own/OwnFrame.m` | +373 | `SGROwnFrame`, `SGROwnDress`, `SGROwnFramePage` — 미대체 페이지에 자체 상단 바 프레임과 Safe Area 인셋 주입 |
| `tweak/Sources/Redesigned/Own/OwnKinds.h` | +56 | 자체 페이지 유형별 진입점 선언 (`SGROwnProfileOpen`, `SGROwnCodeShow`, `SGROwnPlaylistsOpen`, `SGROwnItems`) |
| `tweak/Sources/Redesigned/Own/OwnLists.m` | +855 | `SGROwnListPage`, `SGROwnArtistPage`, `SGROwnUserPage`, `SGROwnAboutPage`, `SGROwnFeature` — 앨범·플레이리스트·아티스트·사용자 목록 화면 |
| `tweak/Sources/Redesigned/Own/OwnMirror.m` | +923 | `SGROwnMirrorPage`, `SGROwnUpdatesPage`, `SGROwnPart`, `SGROwnLine` — 0.2초 주기 폴링으로 Spotify 페이지를 자체 화면으로 미러링 |
| `tweak/Sources/Redesigned/Own/OwnPage.h` | +61 | `SGROwnPage` 베이스 컨트롤러 계약 및 활성화/복귀 함수 |
| `tweak/Sources/Redesigned/Own/OwnPage.m` | +750 | `SGROwnPage`, `SGROwnList` — 자체 스크롤 리스트·헤더·뒤로가기·전환 애니메이션 베이스 구현 |
| `tweak/Sources/Redesigned/Own/OwnParts.h` | +119 | 자체 페이지 공용 UI 블록 헤더 |
| `tweak/Sources/Redesigned/Own/OwnParts.m` | +1,391 | `SGROwnBlock`, `SGROwnHead`, `SGROwnSongLine`, `SGROwnTiles`, `SGROwnChips`, `SGROwnField` 등 19종 UI 컴포넌트 |
| `tweak/Sources/Redesigned/Own/OwnPlaylists.m` | +190 | `SGROwnPlaylistsPage` — 자체 플레이리스트 목록 및 정렬(`spotifyglass.redesign.own.playlistSort`) |
| `tweak/Sources/Redesigned/Own/OwnProfile.m` | +411 | `SGROwnProfilePage`, `SGROwnFace` — 자체 프로필·청취 내역·아티스트·Wrapped 진입 화면 |
| `tweak/Sources/Redesigned/Own/OwnSheet.h` | +23 | 자체 시트 호스팅 계약 (`SGROwnSheetTakes`, `SGROwnSheetHold` 등) |
| `tweak/Sources/Redesigned/Own/OwnSheet.m` | +387 | `SGROwnSheet`, `SGROwnKept` — 시트 내비게이션 스택 보관 및 가로채기 |
| `tweak/Sources/Redesigned/Own/OwnTabs.m` | +987 | `SGROwnHomePage`, `SGROwnLibraryPage`, `SGROwnSearchPage`, `SGROwnRecentsPage`, `SGROwnSavedPage`, `SGROwnGenrePage` 등 탭 루트 화면 |

- **동작 요약:** Spotify의 원본 뷰 컨트롤러를 숨긴 채 그 위에 `Own/`이 직접 그린 전체 화면 클라이언트 UI를 덮어씌웁니다. 데이터는 `OwnData.m`이 내부 메타데이터/프로토버퍼를 읽어 구성하고, 지원하지 않는 화면은 `OwnMirror.m`과 `OwnFrame.m`이 원본 뷰 트리를 폴링해 흉내 내거나 상단 프레임만 덮습니다.
- **보류 사유:**
  - **유지보수 리스크:** 단일 폴더에 7,988줄 규모의 독자 앱 UI를 추가로 떠안아야 하며, Spotify가 페이지 클래스·URI 라우팅·프로토버퍼 스키마를 바꿀 때마다 전체 화면이 깨집니다.
  - **아키텍처 충돌:** Retrine이 이미 관리하는 `Redesigned/` 화면별 모듈(홈·보관함·검색·앨범·아티스트·플레이리스트·프로필), 좋아요 맞춤 필터, AI 아티스트 배지, 커스텀 아트워크·영상, Pixie 다운로드 UI, 줌 전환 등과 전면 충돌하며 이중 경로를 만듭니다.
  - **전역 훅 안정성:** `OwnCover.x`가 `UIWindow` 히트 테스트, `UIViewController presentViewController:animated:completion:`, `SPNavigationController pushViewController:animated:`를 가로채므로 모달·시트·딥링크·시스템 알림과의 상호작용 버그를 추적하기 어렵습니다.
  - **규칙 불일치:** `uxvify.*` 식별자·키와 비현지화 영문 문자열이 광범위하게 혼재되어 있습니다.
- **향후 재검토 조건:** 전체 페이지 덮어쓰기 구조는 채택하지 않습니다. `OwnCode.m`(Spotify 코드 조회 시트)처럼 독립적으로 분리 가능한 개별 유틸리티만 실제 사용자 수요가 확인될 때 기존 `Redesigned/` 및 `Shared/` 규약에 맞춰 소규모 모듈로 새로 작성합니다.

---

### 4.2 Spotify 설정·계정 미러링

- **규모:** 신규 12개 파일, **+2,645 / -0줄**

| 파일 | 줄 수 | 주요 심볼 및 역할 |
|---|---|---|
| `tweak/Sources/App/SpotifyPages.h` | +5 | `SGSettingsRowButton`, `SGSettingsPressed` 선언 (`SGSpotifySettingsPage`는 `.m` 내부 비공개) |
| `tweak/Sources/App/SpotifyPages.m` | +803 | `SGSettingsPart`, `SGSpotifySettingsPage` — Spotify 설정 하위 페이지를 초기 4초간 0.3초마다, 이후 4틱(1.2초)마다 지속 폴링해 `SGModPage` 스타일 목록으로 재구성 |
| `tweak/Sources/App/SpotifyRows.h` | +8 | `SGSpotifyRowGroup`, `SGWithSpotifyRows`, `SGReadSpotifyRows`, `SGReadingSpotifyRows` 선언 (`SGSpotifyEntry`는 `.m` 내부 비공개) |
| `tweak/Sources/App/SpotifyRows.m` | +328 | `SGSpotifyEntry` — Spotify 설정 루트 `UICollectionView` 셀 텍스트·버튼을 읽고 사전 매핑 테이블로 아이콘을 지정해 항목 목록 생성 및 탭 전달 |
| `tweak/Sources/Redesigned/Pages/AccountSheet.h` | +5 | 계정 시트 진입 선언 |
| `tweak/Sources/Redesigned/Pages/AccountSheet.x` | +790 | `%hook _TtC23SideDrawer_PlatformImpl18SideDrawerProvider` (`onScreenEdgeGestureWithGesture:` 억제), `%hook UIViewController` (`presentViewController:animated:completion:`) — 사이드 드로어를 `SGRAccountBar` 시트로 재구성하고 25개 피처 플래그를 강제 비활성화 |
| `tweak/Sources/Redesigned/Pages/AccountLayout.h` | +11 | 계정 시트 섹션 배치 헤더 |
| `tweak/Sources/Redesigned/Pages/AccountLayout.m` | +183 | `SGRAccountOrder`, `SGRAccountBlock` — 계정 시트 내 항목 순서와 카드 그룹화 |
| `tweak/Sources/Redesigned/Pages/SGRGroupedList.h` | +22 | 그룹 카드 리스트 공용 헤더 |
| `tweak/Sources/Redesigned/Pages/SGRGroupedList.m` | +251 | `SGRGroupCardView`, `SGRGroupPiece` — `UICollectionView` 셀을 iOS 설정 스타일 둥근 그룹 카드로 감싸는 공용 뷰 |
| `tweak/Sources/Redesigned/Pages/SettingsGroups.x` | +122 | `%hook UICollectionView`, `SGRSettingsShade` — `_TtC21Settings_PlatformImpl26SettingsListViewController`의 셀을 `layoutSubviews`마다 그룹 카드로 재래핑 |
| `tweak/Sources/Redesigned/Pages/PersonalPages.x` | +117 | `_TtC23Recents_RecentsPageImpl21RecentsViewController`, `_TtC22YourUpdates_CommonImpl32NotificationCenterViewController`의 목록 레이아웃·카드 스타일 재구성 |

- **동작 요약:** Spotify의 네이티브 설정 화면, 사이드 드로어, 최근 재생, 알림 센터를 런타임에 탐색해 레이블·버튼·체크마크 등을 추출한 뒤, 그룹 카드 UI로 다시 그리거나(`SettingsGroups.x`, `PersonalPages.x`, `AccountSheet.x`) `SGSpotifySettingsPage`로 미러링(`SpotifyPages.m`, `SpotifyRows.m`)합니다. 루트 설정 목록의 아이콘은 `SpotifyRows.m`의 매핑 테이블로 할당하며, `AccountSheet.x`는 사이드 드로어 가장자리 스와이프를 막고 구독 플랜 행(`ios-system-your-plan-sidedrawer.is_row_enabled`)·캠프파이어·청취 활동 관련 25개 플래그를 강제로 끕니다.
- **보류 사유:**
  - **취약한 뷰 트리 스크래핑:** Spotify 비공개 Swift 클래스명(`_TtC23SideDrawer_PlatformImpl18SideDrawerProvider`, `_TtC21Settings_PlatformImpl26SettingsListViewController`, `_TtC23Recents_RecentsPageImpl21RecentsViewController`, `_TtC22YourUpdates_CommonImpl32NotificationCenterViewController`)과 파일프라이빗 리스트 클래스(`_TtC23SideDrawer_ListPageImplP33_EC26843CE7F7B34D401C435D0D00839328SideDrawerListCollectionView`), 셀 내부 폰트 굵기·접근성 식별자·라벨 위치 휴리스틱에 의존합니다. Spotify 마이너 업데이트나 비영어권 로케일에서 설정 행이 누락되거나 잘못된 행을 클릭할 위험이 큽니다.
  - **성능 및 훅 충돌:** `SettingsGroups.x`는 전역 `UICollectionView layoutSubviews`를, `AccountSheet.x`는 전역 `UIViewController presentViewController:animated:completion:`을 훅하며, `SpotifyPages.m`은 초기 4초(또는 구조 확정 전) 동안 `0.3s` 간격으로, 이후에는 4틱당 1회(`1.2s` 간격)로 페이지를 떠날 때까지 뷰 트리를 계속 스캔합니다(4초는 빈 화면 포기 기준 `kGiveUp`이자 고빈도 구간). 또한 `AccountSheet.x`의 25개 플래그 강제 차단은 Spotify 기본 구독 플랜 행·소셜·청취 활동 기능에 광범위한 부작용을 남깁니다.
  - **유지보수 중복:** Retrine은 이미 `ModSettings` 진입 경로(홈 탭 길게 누르기, 사이드 메뉴, Spotify 설정 하단)와 `SGSettingsSearch`를 유지하고 있어 Spotify 내부 설정 전체를 복제해 렌더링할 실익 대비 회귀 위험이 과도합니다.
- **향후 재검토 조건:** 뷰 트리 스크래핑 대신 `SPTPreferences`나 공식 딥링크 URI처럼 안정적인 계약으로 접근 가능한 설정 항목만 선별할 수 있을 때, 또는 특정 화면(예: 최근 재생/알림 카드 스타일)의 독립 수요가 검증될 때 최소 훅 범위로 재설계합니다.

---

### 4.3 Apple Music / Mix 전체 테마 프리셋 전환 및 화면별 오버라이드

- **규모:** 총 21개 파일 (신규 20 · 수정 1), **+1,800 / -0줄**

| 파일 | 상태 및 줄 수 | 주요 심볼 및 역할 |
|---|---|---|
| `tweak/Sources/App/Appearance/AppleMusic.m` | 신규, +157 | `SGAppleMusicLook` — `lookValues`로 84개 키(딕셔너리 60 + 루프 24)와 미지원 iOS 조건부 1개(`SGKeyRedesignUntested`) 일괄 적용, `lookUnset`으로 18개 키 및 `SGRNavbarStoredKeys()` 초기화, 직전 값 스냅샷 저장 |
| `tweak/Sources/Redesigned/Kit/SGRAppleMusic.h` | 신규, +23 | `SGRKeyAppleMusicBefore`, `SGRAppleMusicRevision = 6`, `spotifyglass.redesign.{pages,player,search,settings}.mix` 선언 |
| `tweak/Sources/Redesigned/Kit/SGRAppleMusic.m` | 신규, +71 | Apple Music 프리셋 활성화 여부 판정(`SGRAppleMusicApplied`), 원복(`SGRAppleMusicTakeBack`), 개별 키 양보(`SGRAppleMusicYieldTo`) |
| `tweak/Sources/Redesigned/Home/HomeMix.h` | 신규, +15 | `spotifyglass.redesign.home.mix` 헤더 |
| `tweak/Sources/Redesigned/Home/HomeMix.m` | 신규, +258 | `SGRMixHero`, `SGRMixGround` — Mix 스타일 홈 히어로·배경 |
| `tweak/Sources/Redesigned/Search/SearchMix.h` | 신규, +6 | Mix 검색 헤더 |
| `tweak/Sources/Redesigned/Search/SearchMix.m` | 신규, +251 | `SGRMixSearchField`, `SGRMixSearchBlur` — 검색 상단 고정 필드 및 블러 |
| `tweak/Sources/Redesigned/Pages/SettingsMix.h` | 신규, +13 | Mix 설정 헤더 |
| `tweak/Sources/Redesigned/Pages/SettingsMix.m` | 신규, +250 | `SGRSettingsGround`, `SGRSettingsBlur`, `SGRSettingsHeadView`, `SGRSettingsField` — Mix 스타일 통합 설정 상단 바·검색창 |
| `tweak/Sources/Redesigned/Player/PlayerDock.h` | 신규, +15 | 플레이어 도크 헤더 |
| `tweak/Sources/Redesigned/Player/PlayerDock.m` | 신규, +285 | `SGRMixDock`, `SGRMixModes`, `SGRMixButton` — Mix 스타일 원형 컨트롤·하단 도크 |
| `tweak/Sources/Redesigned/Kit/SGRWhiteAccent.m` | 신규, +16 | `SGRWhiteAccent` (`+load`) — 최초 1회 강조색을 `0xFFFFFF`로 덮어쓰고 자동 강조색 해제 (`spotifyglass.redesign.accent.whitened`) |
| `tweak/Sources/Redesigned/Kit/SGRLiveArtwork.m` | 신규, +18 | `SGRLiveArtwork` (`+load`) — 최초 1회 앨범·아티스트·플레이리스트·전체 움직이는 커버 4종 강제 활성화 (`spotifyglass.redesign.motion.lit`) |
| `tweak/Sources/Redesigned/Kit/SGRCoverMatch.h` | 신규, +4 | 커버 대표색 추출 헤더 |
| `tweak/Sources/Redesigned/Kit/SGRCoverMatch.m` | 신규, +96 | 48×48 픽셀 LAB 색공간 24-bin 히스토그램 기반 커버 색상 추출 |
| `tweak/Sources/Redesigned/Pages/MusicPages.h` | 신규, +10 | `SGRMusicPageOf` 선언 |
| `tweak/Sources/Redesigned/Pages/MusicPages.m` | 신규, +34 | 리스폰더 체인과 클래스명 부분 일치로 일반·스타일·아티스트 페이지 분류 |
| `tweak/Sources/Redesigned/Pages/MusicRows.x` | 신규, +93 | `SGRPassView`로 `_TtC12Element_List18CollectionViewCell` · `Encore7ListRow` 행 구분선 강제 삽입 |
| `tweak/Sources/Redesigned/Pages/MusicGrounds.x` | 신규, +90 | 칩·장르 헤더(`_TtC20Browse_GenrePageImpl10HeaderView`)·플레이리스트 생성 시트 배경 및 파일프라이빗 클래스(`_TtC35PlaylistCreation_CreatePlaylistImplP33_1BAFA347109253BD7C721ADFE1F0C85C12GradientView`) 숨김 |
| `tweak/Sources/Redesigned/Pages/MusicHeadings.x` | 신규, +61 | `SPTEncoreLabel` 섹션 제목 폰트·프레임 재지정 |
| `tweak/Sources/Redesigned/Pages/GenreGlass.x` | 수정, +34/-0 | `SGRAppleMusic()` 활성 시 최근 항목 칩의 유리 효과·배경·테두리를 제거하는 `plainChip` 분기 추가 |

- **동작 요약:** 단일 프리셋(`SGAppleMusicLook`)과 화면별 Mix 플래그(`spotifyglass.redesign.{home,pages,player,search,settings}.mix`)로 Retrine의 외형 설정 84개(재설계 미지원 iOS에서는 `SGKeyRedesignUntested` 포함 85개)를 한 번에 재작성하고, 추가로 `SGRPassView` 패스와 `+load` 초기화기를 통해 행 구분선·제목 폰트·칩·강조색·움직이는 커버까지 전역 오버라이드합니다.
- **보류 사유:**
  - **사용자 설정 침범:** `SGRWhiteAccent.m`과 `SGRLiveArtwork.m`은 `+load` 시점에 사용자 동의 없이 기존 강조색·모션 설정을 덮어쓰며, `AppleMusic.m`의 84개(+조건부 1개) 키 일괄 변경은 Retrine의 비주얼 모드(`SGVisualMode`), 테마 저장소(`SGRThemeStore`), 백업·복원(`Backup.m`) 상태와 충돌하기 쉽습니다.
  - **`main` 구현과 중복:** 홈 My Mix 히어로(`HomeMyMixHero.m`), 탐색 개편(`ExploreBrowse.m`), 커버 색상 추출(`SGRPalette.m`, `SGRPlayingColour.m`)은 이미 Retrine `main`에 별도 구현되어 있습니다.
  - **높은 결합도:** `MusicGrounds.x`·`MusicRows.x`·`MusicHeadings.x`는 `Encore`/`Reprise`/`Browse_GenrePageImpl` 내부 클래스와 파일프라이빗 Swift 심볼 해시(`P33_1BAFA347...`)에 의존해 Spotify 업데이트 시 회귀 가능성이 큽니다.
- **향후 재검토 조건:** `+load` 강제 변이와 대규모 키 일괄 덮어쓰기는 도입하지 않습니다. `PlayerDock`이나 개별 시각 스타일처럼 독립 가치가 있는 항목만 Retrine 정식 테마/프리셋 구조 및 `Backup.m` 규약에 맞춰 선택형 옵션으로 개별 검토합니다.

---

### 4.4 전역 UIKit 애니메이션 훅

- **규모:** 신규 3개 파일, **+305 / -0줄**

| 파일 | 줄 수 | 주요 훅 및 역할 |
|---|---|---|
| `tweak/Sources/Redesigned/Kit/SGRArrive.h` | +8 | `SGRArrive`, `SGRArriveAcross`, `SGRSpringLayer` 등 진입 애니메이션 공용 선언 |
| `tweak/Sources/Redesigned/Kit/SGRArrive.x` | +237 | `%hook UICollectionView`, `%hook UITableView`, `%hook UIImageView` (`SGRedesignedUI() && SGRAppleMusic()` 조건부 활성화) — 화면 진입·스크롤 시 셀을 지수 압축 지연(`kMostSteps = 9`, `kStep = 0.032s`, `kFade = 0.34s`, 60~120Hz `CAFrameRateRange`)으로 순차 상승 등장시키며 고속 스크롤(`speed > 1500`) 시 억제. 메인 스레드에서 비어 있던 리스트 행 하위 이미지(너비 `40~420pt`, 높이 `40pt` 이상) 로드 시 `CATransition` 페이드 추가 |
| `tweak/Sources/Redesigned/Kit/SGRPressAll.x` | +60 | `%hook UIControl`, `%hook UIButton` (`SGRedesignedUI() && SGRAppleMusic()` 조건부 활성화) — `SG`/`_UI` 접두사·시스템 입력 컨트롤·키보드/TextEffects 윈도우·`PressWatcher` 보유 뷰·네비게이션/탭 바 하위·비항등 `transform`·크기 범위(`12pt` 미만 또는 높이 `260pt` 초과)를 제외한 컨트롤의 `setHighlighted:`에 눌림 축소 애니메이션 적용 |

- **동작 요약:** 재설계 UI와 Apple Music 모드가 모두 켜졌을 때(`SGRedesignedUI() && SGRAppleMusic()`) 전역 `UICollectionView`/`UITableView`/`UIImageView`/`UIControl`/`UIButton` 메서드를 훅해 조건에 맞는 리스트 행·이미지·컨트롤에 등장·페이드·눌림 애니메이션을 주입합니다.
- **보류 사유:**
  - **성능·배터리 리스크:** 고속 스크롤 억제와 대상 필터를 두더라도 앱 전체 리스트의 `layoutSubviews`, 모든 `UIImageView setImage:`, 모든 `UIControl`/`UIButton setHighlighted:` 핫 패스에 훅이 상시 개입하고 120Hz `CAAnimation`·`CATransition`을 생성하므로 스크롤 프레임 드롭·발열·배터리 소모 위험이 남아 있습니다.
  - **시각·상호작용 충돌:** 이미 자체 `transform`이나 레이어 애니메이션을 사용하는 Spotify 컴포넌트, 미니 플레이어, 가사 스크롤, 앨범 커버 줌 전환 등과 간섭해 깜빡임이나 위치 어긋남을 유발할 수 있습니다.
  - **테스트·회귀 범위 과다:** 전역 UIKit 클래스 훅은 특정 화면 수정이 앱 전체 UI에 부작용을 미치므로 유지보수·원인 분리가 어렵습니다.
- **향후 재검토 조건:** 전역 UIKit 클래스 훅은 채택하지 않습니다. 향후 모션 강화 수요가 있을 경우 Retrine이 직접 소유하는 뷰/컨트롤러로 대상을 엄격히 한정하고, 동작 줄이기·저전력·발열 상태 자동 비활성화 및 실기기 120Hz 스크롤 프로파일링을 통과하는 조건으로만 선택 옵션으로 검토합니다.

---

### 4.5 기존 기능 제거·리브랜딩·비현지화 예외

- **규모:** 기능 제거·예외 4개 파일 (**+164 / -82줄**) + `uxvify` 문자열/식별자 추가 총 **110개 파일** (기존 파일 수정 90 · 신규 파일 20 / 경로별 `extension/` 68 · `tweak/` 41 · `scripts/` 1 / 확장자별 `.strings` 54, `.m` 33, `.json` 12, `.x` 6, `.h` 2, `.plist` 2, `.txt` 1; `RecapStory.m`과 `scripts/strings-allow.txt`는 두 집계에 모두 포함)

| 대상 | 상태 및 줄 수 | 동작 요약 |
|---|---|---|
| `tweak/Sources/Shared/ListeningStats/StatsGone.x` | 신규, +91/-0 | `%hook SPTLinkDispatcherImplementation`, `%hook SPNavigationController`, `%hook UINavigationController`, `%hook UIViewController`로 `spotify:listeningstats`·`spotify:user-highlight` 링크와 `HighlightsStats` 화면을 차단·강제 닫기 |
| `tweak/Sources/Shared/ListeningStats/RecapStory.m` | 수정, +16/-53 | 연말 요약(Recap) 자동 안내 프롬프트(`announceIfDue`, `promptWhenClear`, `sg_recapAnnouncement`) 삭제 및 내보내기 파일명을 `Retrine-Recap-`에서 `uxvify-Recap-`로 변경 |
| `tweak/Sources/App/Onboarding/Onboarding.x` | 삭제, +0/-29 | 첫 실행 시 홈 화면 위에 시작 둘러보기 및 버전별 What's New를 띄우는 `_TtC19Home_FunkisPageImpl20FunkisViewController` 훅 파일 전체 삭제 |
| `uxvify` 리브랜딩 및 참조 (110개 파일) | 수정 90 · 신규 20 | 기존 파일 90개에 브랜드 명칭 치환·`uxvify.*` 식별자(`NavbarLayout.m`, `TabBar.x` 등)·예외 참조(`scripts/strings-allow.txt`) 반영 및 신규 파일 20개 내 `uxvify.*` 식별자·문구 추가 |
| `scripts/strings-allow.txt` | 수정, +57/-0 | `scripts/check-strings.py` 현지화 검사를 통과시키기 위해 영문 하드코딩 UI 문자열(`Search all settings`, `Discover`, `Auto-scroll`, `Our own pages`, `Spotify Code` 등)과 비표시 폰트 워밍업 문자열(`PlayerField.x` 영숫자 목록) 포함 총 57줄을 예외 목록에 추가 |

- **보류 사유:**
  - **기존 기능 훼손:** 청취 통계·하이라이트 화면 강제 차단(`StatsGone.x`), 연말 Recap 안내 제거(`RecapStory.m`), 첫 실행 둘러보기·What's New 삭제(`Onboarding.x`)는 Retrine 사용자가 기대하는 기존 기능을 동의 없이 제거합니다.
  - **브랜드·정책 불일치:** 110개 파일(수정 90 · 신규 20)에 걸친 `uxvify` 리브랜딩 및 식별자는 외부 포크 배포용 변경이며 Retrine 본선에 적용할 수 없습니다.
  - **현지화 원칙 위반:** Retrine은 12개 언어(`cs`, `de`, `en`, `es`, `it`, `ko`, `pl`, `ru`, `uk`, `vi`, `zh-Hans`, `zh-Hant`) 전체 번역을 `scripts/check-strings.py`로 강제합니다. `scripts/strings-allow.txt`에 사용자 노출 영문 문자열을 대량 예외 등록(비표시 폰트 워밍업 1줄 포함 총 57줄)하는 방식은 품질 게이트 우회에 해당합니다.
- **향후 재검토 조건:** 이 범주는 **영구 제외**합니다. 청취 통계나 안내 숨김에 대한 별도 사용자 요청이 생길 경우에도 강제 제거가 아니라 기본 꺼짐(opt-in) 설정과 12개 언어 전체 번역을 전제로 별도 구현합니다.
