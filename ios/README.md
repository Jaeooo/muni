# Muni iOS

파일을 책처럼 한 쪽씩 넘겨 읽는 뷰어다. 편집, AI, 탭은 없다. 아직 초안이다.

| 화면 | 동작                                                                                                                                                                |
| ---- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 문서 | 가져온 파일이 표지로 보인다. PDF는 첫 쪽이, 다른 파일은 한 번 연 뒤부터 첫 그림이나 첫 글이 표지가 된다. 최근에 읽은 것이 앞에 온다. 길게 누르면 공유하거나 지운다. |
| 읽기 | 화면의 양옆을 누르거나 밀면 쪽이 넘어간다. 화면 한가운데를 누를 때만 제목, 목차, 보기 단추가 나오고, 쪽을 넘기면 사라진다.                                          |
| 보기 | 밝게·종이·어둡게, 고딕·명조, 글자 크기를 바꾼다. 바꾼 뒤에도 읽던 문장이 있는 쪽에 머문다.                                                                          |

PDF, EPUB, Markdown, TXT만 연다. 파일을 가져오면 앱의 폴더에 사본을 만들고, 그 폴더는 파일 앱에서도 보인다.

## 구조

- `Muni/`: SwiftUI 앱. PDF는 iOS의 PDFKit이 그린다.
- `web/`: PDF가 아닌 파일을 쪽으로 나누는 페이지. 파일을 HTML로 바꾸는 코드는 데스크톱 앱의 `src/main/convert.ts`를 같이 쓴다. 책에 든 스크립트는 실행되지 않는다.
- `project.yml`: Xcode 프로젝트의 원본. XcodeGen이 이 파일로 `Muni.xcodeproj`를 만든다.

## 빌드

Mac에서 저장소 폴더를 열고 실행한다. Xcode와 XcodeGen(`brew install xcodegen`)이 필요하다.

```sh
npm ci
npm run build:ios
xcodegen --spec ios/project.yml
open ios/Muni.xcodeproj
```

`ios` 브랜치를 GitHub에 올리면 `.github/workflows/ios.yml`이 시뮬레이터에서 앱을 시험하고 화면을 찍어 `pictures`로 남긴다. 시험에 쓰는 책은 `node ios/samples.cjs ios/build/samples`로 만든다.

Windows에서는 `web/`만 시험할 수 있다. `npm run build:ios` 다음에 `npx electron ios/check-page.cjs`를 실행한다.

## 아직 없는 것

- 암호가 걸린 PDF
- 서점에서 산 전자책처럼 DRM(복사 방지)이 걸린 책
- 본문 검색, 책갈피, 하이라이트
- Markdown 파일 옆에 있는 그림과 웹에 있는 그림
- 책이 정한 글꼴과 서식. 앱의 서식으로만 보인다. 스타일시트가 `/* muni-book */`로 시작하는 EPUB만 책의 서식을 함께 쓴다.
- 영어 화면
