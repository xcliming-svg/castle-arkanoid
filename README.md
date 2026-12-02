# Castle Arkanoid

Godot 4.7.2 Standard · 정적 GDScript · Compatibility · 1024×576

[개발 프리뷰](https://xcliming-svg.github.io/castle-arkanoid/) · [빌드 및 배포](https://github.com/xcliming-svg/castle-arkanoid/actions) · [설계와 완료 기준](docs/framework.md)

## 실행

같은 버전의 Godot에서 project.godot을 열고 F5를 누른다. 타이틀에서 시작해 새 게임을 선택한다. 전투장과 스킬 트리의 ‘흐름 검증용 조작’으로 다음 화면, 성공·실패, 명시적 테스트 저장을 확인할 수 있다. ESC로 일시정지하며, 설정에서 화면 모드와 버스별 음량·음소거를 저장한다. Web에서는 전체 화면 진입에 직접 입력이 필요하다.

## PowerShell에서 검증

Godot 콘솔 실행 파일을 PATH에 등록하거나 다음 명령의 godot을 해당 파일 경로로 바꾼다. 내보내기는 4.7.2.stable 템플릿이 필요하다.

```powershell
godot --version
godot --headless --path . --import
godot --headless --path . tests/framework_test.tscn
godot --headless --path . --quit-after 10
New-Item -ItemType Directory -Force build/web,build/windows | Out-Null
godot --headless --path . --export-release Web build/web/index.html
godot --headless --main-pack build/web/index.pck --quit-after 10
godot --headless --path . --export-release "Windows Desktop" build/windows/CastleArkanoid.exe
& .\build\windows\CastleArkanoid.exe
```

버전은 4.7.2.stable, 통합 검사는 FRAMEWORK_QA의 failures=0, 기동 검사는 CASTLE_ARKANOID_READY를 확인한다. 테스트가 의도적으로 요청한 QA_UNKNOWN_KEY 경고 외에 스크립트·엔진 오류가 없어야 한다. Windows 실행 파일에서 한글, 키보드·마우스, 전체 화면 전환, ESC와 저장 후 재시작을 확인한다.

## 저장 및 리소스

user:// 아래 framework-session 및 settings 파일은 각각 두 세대를 유지한다. 저장소 오류나 지원 범위를 벗어난 버전은 UI에 표시한다. 손상된 두 사본이나 미지원 파일은 게임을 종료한 상태에서 백업 후 복구한다. 비정상 종료 직후 쓰기만 계속 실패하면 실행 중인 다른 인스턴스가 없는지 확인한 다음 해당 .lock 디렉터리를 제거한다. Web 지속성은 브라우저 저장소 권한에 따른다.

한국어 번역은 data/i18n/ko.po에 있다. 테마 글꼴은 OFL Noto Sans CJK KR에서 현재 번역에 쓰는 글리프를 추출한 FontFile이다. 번역 추가 시 같은 글꼴의 글리프를 보강하거나 언어별 fallback을 연결하고 통합 검사로 범위를 확인한다. 라이선스는 data/ui/FONT-LICENSE.txt에 있다.

demo/는 로컬 시각·기획 참조이며 Git과 Godot 임포트에서 제외한다. 작업 브랜치는 devel로 통합하고 Pages는 devel의 Web 및 Windows 검사 통과 후 배포한다. 브랜치 병합 정책은 AGENTS.md를 따른다.
