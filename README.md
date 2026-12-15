<div align="center">

<img src="docs/icon.png" width="96" alt="업무관리 아이콘">

# 업무관리

화면 끝에 숨어 있다가 마우스를 대면 나오는 업무 기록 패널입니다.<br>
한 일을 사업별로 바로 적어 두고, 주간 보고용 정리를 버튼 하나로 복사합니다.

[![최신 버전](https://img.shields.io/github/v/release/2junhee07/worklog-panel?label=%EC%B5%9C%EC%8B%A0%20%EB%B2%84%EC%A0%84)](https://github.com/2junhee07/worklog-panel/releases/latest)
![macOS 15 이상](https://img.shields.io/badge/macOS-15%2B-black?logo=apple)
![Windows 10/11](https://img.shields.io/badge/Windows-10%20%7C%2011-0078D4?logo=windows)

**[다운로드](https://github.com/2junhee07/worklog-panel/releases/latest)**

</div>

<table>
  <tr>
    <td align="center"><img src="docs/list.png" width="250" alt="목록 화면"><br>목록</td>
    <td align="center"><img src="docs/calendar.png" width="250" alt="캘린더 화면"><br>캘린더</td>
    <td align="center"><img src="docs/week.png" width="250" alt="주간 화면"><br>주간</td>
  </tr>
</table>

## 기능

- **화면 끝에서 열기** — 화면 왼쪽이나 오른쪽 끝에 커서를 잠깐 대면 패널이 나오고, 벗어나면 들어갑니다. 핀을 누르면 열어 둔 채로 폭을 조절할 수 있습니다.
- **빠른 기록** — 제목만 적고 Enter. 내용, 사업, 시킨 사람, 날짜는 필요할 때만 고릅니다.
- **여러 날짜** — 하루, 띄엄띄엄 여러 날, 시작일부터 끝나는 날까지의 기간을 한 기록에 담습니다.
- **목록** — 사업별 폴더를 진행중·대기·종료로 나눠 보고, 제목·내용·시킨 사람·사업 이름으로 검색합니다.
- **캘린더** — 달력에서 날짜를 누르면 그날 한 일이 나옵니다.
- **주간** — 이번 주 기록을 사업별로 모아 보고, `사업별 정리 복사`로 아래처럼 복사합니다.

```
[A사업]
- 12/14 견적서 작성 (김부장)
  거래처 3곳 단가 비교
- 12/14–12/15 현장 점검 출장 (박과장)

[B사업]
- 12/15 계약서 검토 (김부장)
```

## 설치

[Releases](https://github.com/2junhee07/worklog-panel/releases/latest)에서 내 컴퓨터에 맞는 파일을 받습니다.

### macOS

1. `WorklogPanel-<버전>.dmg`를 열고 `업무관리`를 응용 프로그램(Applications) 폴더로 끌어 넣습니다.
2. 응용 프로그램 폴더에서 실행합니다. dmg 안에서 바로 실행하면 로그인 시 자동 실행이 잘못된 위치로 등록됩니다.
3. Apple 인증을 받지 않은 앱이라 처음엔 열리지 않습니다. 시스템 설정 › 개인정보 보호 및 보안에서 **그래도 열기**를 누릅니다.

macOS 15 이상, Apple Silicon(M1 이상) 맥에서 동작합니다. macOS 26에서는 Liquid Glass로 보입니다.

### Windows

1. `WorklogPanel-Setup-<버전>.exe`를 실행하면 바로 설치되고 켜집니다.
2. 서명하지 않은 설치 파일이라 "Windows의 PC 보호" 창이 뜹니다. **추가 정보 › 실행**을 누릅니다.

Windows 10·11 64비트에서 동작합니다.

두 버전 모두 처음 실행할 때 로그인 시 자동 실행이 켜집니다. 메뉴바(맥) 또는 작업 표시줄 오른쪽 아래(윈도우) 아이콘의 메뉴에서 끌 수 있습니다.

## 데이터

기록은 내 컴퓨터에만 저장되고 어디로도 전송되지 않습니다.

| | 위치 |
|---|---|
| macOS | `~/Library/Application Support/업무관리/data.json` |
| Windows | `%APPDATA%\업무관리\data.json` |

두 버전의 파일 형식이 같아서, 파일을 옮기면 다른 컴퓨터에서도 그대로 열립니다. 아이콘 메뉴의 `데이터 폴더 열기`로 바로 갈 수 있습니다.

## 직접 빌드

맥 앱은 Swift·SwiftUI, 윈도우 앱은 Electron으로 따로 만들었고 화면과 데이터 형식을 똑같이 맞췄습니다.

```sh
cd macos
swift test
./scripts/build-dmg.sh      # dist/업무관리-<버전>.dmg
```

```sh
cd windows
npm ci
npm test
npm run dist                # dist/WorklogPanel-Setup-<버전>.exe
```

윈도우 설치 파일은 `main`에 `windows/`가 바뀌어 올라오면 GitHub Actions가 Windows에서 빌드합니다.

## 폴더 구조

```
macos/
  Sources/Backend/      날짜·데이터 모델, data.json 저장, 검색, 주간 정리, 패널 표시 규칙 (WorklogCore)
  Sources/Frontend/     메뉴바 아이콘, 화면 끝 패널 창, SwiftUI 화면
  Tests/                Backend 테스트
  scripts/              dmg 만들기
windows/
  src/core.js           macos의 Backend와 같은 규칙을 옮긴 데이터·날짜 로직
  src/main.js           트레이 아이콘, 화면 끝 패널 창
  src/renderer/         패널 화면 (Preact)
  test/                 core.js 테스트
docs/                   README 이미지
```
