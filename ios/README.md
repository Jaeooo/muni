# Muni iOS

파일을 책처럼 한 쪽씩 넘겨 읽는 뷰어다. 편집, AI, 탭은 없다. 아직 초안이다.

| 화면 | 동작                                                                                                                                                                                                           |
| ---- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 서재 | 가져온 파일이 표지로 보인다. PDF는 첫 쪽이, 다른 파일은 한 번 연 뒤부터 첫 그림이 표지가 된다. 그림이 없으면 제목과 파일 종류를 적은 표지가 보인다. 최근에 읽은 것이 앞에 온다. 길게 누르면 공유하거나 지운다. |
| 읽기 | 화면의 양옆을 누르거나 밀면 쪽이 넘어간다. 화면 한가운데를 누를 때만 목차, 보기 단추와 쪽 막대가 나오고, 쪽을 넘기면 사라진다. 쪽 막대를 끌었다 놓으면 그 쪽으로 간다.                                         |
| 보기 | 글자 크기, 명조·고딕, 자동·밝게·종이·어둡게를 바꾼다. 자동은 iPhone 설정을 따른다. 바꾼 뒤에도 읽던 문장이 있는 쪽에 머문다.                                                                                   |

화면의 색, 글자, 간격과 동작 규칙은 [디자인 시스템](DESIGN.md)에 있다. 앱 아이콘은 `npx electron ios/icon.cjs`가 그린다.

PDF, EPUB, Markdown, TXT만 연다. 파일을 가져오면 앱의 폴더에 사본을 만들고, 그 폴더는 파일 앱에서도 보인다.

## 구조

- `Muni/`: SwiftUI 앱. PDF는 iOS의 PDFKit이 그린다.
- `web/`: PDF가 아닌 파일을 쪽으로 나누는 페이지. 파일을 HTML로 바꾸는 코드는 데스크톱 앱의 `src/main/convert.ts`를 같이 쓴다. 책에 든 스크립트는 실행되지 않는다.
- `Muni/Fonts/`: 화면의 제목에 쓰는 Noto Serif KR. 한자를 빼서 줄인 파일이고, 라이선스는 `OFL.txt`에 있다.
- `project.yml`: Xcode 프로젝트의 원본. XcodeGen이 이 파일로 `Muni.xcodeproj`를 만든다.

## 빌드

Mac에서 저장소 폴더를 열고 실행한다. Xcode와 XcodeGen(`brew install xcodegen`)이 필요하다.

```sh
npm ci
npm run build:ios
xcodegen --spec ios/project.yml
open ios/Muni.xcodeproj
```

`ios` 브랜치를 GitHub에 올리면 `.github/workflows/ios.yml`이 시뮬레이터에서 앱을 시험하고, 찍은 화면과 기록을 시험 묶음의 이름(`ReadingTests` 등)으로 남긴다. 시험에 쓰는 책은 `node ios/samples.cjs ios/build/samples`로 만든다.

Windows에서는 `web/`만 시험할 수 있다. `npm run build:ios` 다음에 `npx electron ios/check-page.cjs`를 실행한다.

## TestFlight에 올리기

유료 Apple Developer Program 계정이 필요하다. 처음 한 번만 준비한다.

1. [Identifiers](https://developer.apple.com/account/resources/identifiers/list)에서 App ID를 만든다. Bundle ID는 `project.yml`에 있는 값과 같아야 한다.
2. [App Store Connect](https://appstoreconnect.apple.com)에서 그 Bundle ID로 iOS 앱을 등록한다.
3. App Store Connect의 사용자 및 액세스 → 통합 → App Store Connect API에서 팀 키를 만든다. 역할은 **관리자(Admin)** 로 한다. 역할이 낮으면 배포용 서명을 할 수 없다. 키 파일(`.p8`)은 한 번만 내려받을 수 있다.
4. GitHub 저장소의 Settings → Secrets and variables → Actions에 네 가지를 넣는다. 키는 저장소나 채팅에 올리지 않는다.

| 이름            | 값                                                                               |
| --------------- | -------------------------------------------------------------------------------- |
| `ASC_KEY`       | `.p8` 파일의 내용 전체                                                           |
| `ASC_KEY_ID`    | 키 ID                                                                            |
| `ASC_ISSUER_ID` | 키 목록 위에 있는 Issuer ID                                                      |
| `APPLE_TEAM_ID` | [멤버십 정보](https://developer.apple.com/account#MembershipDetailsCard)의 팀 ID |

그다음부터는 시험을 통과한 커밋에 `ios-1`, `ios-2`처럼 태그를 붙여 올린다. `.github/workflows/ios-testflight.yml`이 앱을 빌드하고 서명해서 TestFlight로 보낸다. 빌드 번호는 자동으로 올라간다.

```sh
git tag ios-1
git push origin ios-1
```

## 아직 없는 것

- 암호가 걸린 PDF
- 서점에서 산 전자책처럼 DRM(복사 방지)이 걸린 책
- 본문 검색, 책갈피, 하이라이트
- Markdown 파일 옆에 있는 그림과 웹에 있는 그림
- 책이 정한 글꼴과 서식. 앱의 서식으로만 보인다. 스타일시트가 `/* muni-book */`로 시작하는 EPUB만 책의 서식을 함께 쓴다.
