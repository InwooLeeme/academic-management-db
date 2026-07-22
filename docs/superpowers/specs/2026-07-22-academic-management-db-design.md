# 학사 관리 시스템 DB 설계 (Spec)

작성일: 2026-07-22
대상 과제: PostgreSQL 종합 실습 — 학사 관리 시스템 ERD 설계 및 DDL/DML 실습

## 1. 목표 및 성공 기준

PostgreSQL 위에 학사 관리 시스템을 설계·구축하고, 과제 채점표가 요구하는 산출물 2종을 완성한다.

**성공 기준 (채점표 기준):**
- [ ] ERD 완성 — 범례 포함, 관계선 겹침 없음 (제출물 1)
- [ ] 리포트 PDF 완성 — 요구사항 정의서 + 접속 결과 화면 + 문항별 실습 결과(SQL + 결과 화면) (제출물 2)
- [ ] `CREATE DATABASE` / `CREATE SCHEMA` 실행 및 접속 확인
- [ ] 제약 조건 포함 DDL 로 5개 테이블 생성
- [ ] 각 테이블 최소 10건 이상 샘플 데이터
- [ ] 실습 항목별 쿼리: WHERE + ORDER BY / COALESCE / CASE WHEN / 날짜 함수 / 교차 테이블 JOIN
- [ ] 문항마다 SQL 블록과 실행 결과 스크린샷이 1:1로 존재 (누락 감점 방지)

## 2. 환경

- PostgreSQL 17.10 (Homebrew), 로컬 실행 중, 접속 계정 `iin-u`, 인코딩 UTF8
- ERD 도구: dbdiagram.io (DBML)
- 실행/스크린샷: DBeaver

## 3. 산출 구조

```
academic-management-db/
├─ sql/01_ddl.sql        # CREATE DATABASE/SCHEMA/TABLE (제약 조건 포함)
├─ sql/02_insert.sql     # 샘플 데이터 (각 테이블 10건+)
├─ sql/03_queries.sql    # 문항별 조회 쿼리 Q1~Q8
├─ erd/academic.dbml     # dbdiagram.io 붙여넣기용 + 범례
└─ report/report.md      # 요구사항 + 접속 결과 + 문항별 결과 → PDF 변환
```

## 4. 데이터베이스 / 스키마

- 데이터베이스: `academic_db`
- 스키마: `academic`
- 재실행 대비: 스크립트는 초기화 후 재실행 가능해야 함 (`DROP TABLE IF EXISTS ... CASCADE` 를 FK 안전 순서로, 또는 데이터 리셋은 `TRUNCATE ... RESTART IDENTITY CASCADE`)

## 5. 스키마 설계 (5개 테이블)

관계 개요:

```
학과 department ──┬── 교수 professor ──── 과목 course
                  └── 학생 student ──── 수강신청 enrollment ──── 과목 course
                                        (교차 테이블: 학생 × 과목, 다대다 해소)
```

### 5.1 department (학과)
| 컬럼 | 타입 | 제약 |
|------|------|------|
| dept_id | SERIAL | PK |
| dept_name | VARCHAR | NOT NULL, UNIQUE |
| office_phone | VARCHAR | NULL 허용 (COALESCE 데모용) |
| established_year | INT | |

### 5.2 professor (교수)
| 컬럼 | 타입 | 제약 |
|------|------|------|
| prof_id | SERIAL | PK |
| prof_name | VARCHAR | NOT NULL |
| dept_id | INT | FK → department(dept_id) |
| title | VARCHAR | CHECK (조교수 / 부교수 / 정교수) |
| hire_date | DATE | 날짜 함수 데모용 (재직 연수) |

### 5.3 student (학생)
| 컬럼 | 타입 | 제약 |
|------|------|------|
| student_id | SERIAL | PK |
| student_name | VARCHAR | NOT NULL |
| dept_id | INT | FK → department(dept_id) |
| admission_date | DATE | 날짜 함수 데모 (입학년도/경과년수) |
| birth_date | DATE | 날짜 함수 데모 (나이) |
| phone | VARCHAR | NULL 허용 (COALESCE 데모용) |
| status | VARCHAR | CHECK (재학 / 휴학 / 졸업) |

### 5.4 course (과목)
| 컬럼 | 타입 | 제약 |
|------|------|------|
| course_id | SERIAL | PK |
| course_name | VARCHAR | NOT NULL |
| prof_id | INT | FK → professor(prof_id) |
| credit | INT | CHECK (1 ~ 3) |
| semester | VARCHAR | 예: '2024-1', '2024-2', '2025-1' (WHERE 필터용) |

### 5.5 enrollment (수강신청) — 교차 테이블
| 컬럼 | 타입 | 제약 |
|------|------|------|
| enroll_id | SERIAL | PK |
| student_id | INT | FK → student(student_id) |
| course_id | INT | FK → course(course_id) |
| enroll_date | DATE | |
| grade | INT | NULL 허용 (0~100, 수강중은 NULL). COALESCE·CASE WHEN 데모용 |
| — | — | **UNIQUE (student_id, course_id)** — 동일 과목 중복 수강 방지 |

## 6. 샘플 데이터 계획 (각 10건+, 데모 의도적 설계)

INSERT 순서: department → professor → student → course → enrollment (FK 안전 순서)

| 테이블 | 건수 | 의도적으로 심는 값 |
|--------|------|-------------------|
| department | 5 | 컴퓨터공학·전자공학·경영학·수학·영문학. office_phone 1~2개 NULL |
| professor | 6~7 | title 조교수/부교수/정교수 골고루, hire_date 2005~2022 분산 |
| student | 12 | status 재학 8·휴학 2·졸업 2, admission_date 2019~2024 분산, birth_date 다양, phone 2~3명 NULL |
| course | 8 | credit 1~3 혼합, semester 2024-1/2024-2/2025-1 혼합 |
| enrollment | 15+ | 학생×과목 다양 조합, grade 일부 NULL(수강중), 나머지 0~100 분산 |

## 7. 문항별 쿼리 세트 (리포트 문항 = 스크린샷 짝)

| 문항 | 실습 항목 | 쿼리 내용 |
|------|-----------|----------|
| Q1 | WHERE + ORDER BY | 재학생(status='재학')을 학과·학번 오름차순 조회 |
| Q2 | WHERE 복합 조건 | 특정 연도 입학 + 특정 학과 학생 필터 |
| Q3 | COALESCE | 학생 연락처, NULL이면 '연락처 미등록' 출력 |
| Q4 | CASE WHEN | grade 점수 → A/B/C/D/F 등급 컬럼 |
| Q5 | 날짜 함수 | AGE(birth_date) 나이, EXTRACT(YEAR FROM admission_date) 입학년도, 재학 경과년수 |
| Q6 | 날짜 함수 2 | 교수 hire_date 기준 재직 연수 계산·정렬 |
| Q7 | 교차 테이블 JOIN | enrollment ⋈ student ⋈ course ⋈ professor → 학생명·과목명·담당교수·성적 |
| Q8 | JOIN + 집계 (선택/가점) | 과목별 수강 인원, 학과별 재학생 수 GROUP BY |

과제 최소 요구는 Q1~Q7. Q8은 여유 시 추가.

## 8. 제출물 워크플로우

### 8.1 제출물 1 — ERD (dbdiagram.io)
1. `erd/academic.dbml` 작성 → dbdiagram.io 붙여넣기
2. 테이블 배치 드래그로 관계선 겹침 제거 (배치 가이드 제공)
3. 범례 박스 추가: PK/FK 표기, `1 ──< N` 카디널리티, NOT NULL/UNIQUE 설명
4. PNG Export → 리포트 삽입

### 8.2 제출물 2 — 리포트 PDF
1. `report/report.md` 골격:
   - **1. 학사 관리 시스템 요구사항** (아래 정의서)
   - **2. PostgreSQL 접속 결과** — DBeaver 연결 + CREATE DATABASE/SCHEMA 스크린샷
   - **3. 문항별 실습 결과** — Q1~Q8 각각 SQL 블록 + DBeaver 결과 스크린샷
2. DBeaver에서 01→02→03 순서 실행하며 스크린샷 캡처
3. Markdown → PDF 변환 (VS Code 확장 또는 브라우저 인쇄)

### 8.3 요구사항 정의서 (리포트 섹션 1 내용)
- **목적**: 학과·교수·학생·과목·수강신청 정보를 통합 관리
- **주요 기능**: 학생/교수 등록, 과목 개설, 수강신청, 성적 관리, 재학 상태 관리
- **데이터 요구사항**:
  - 학생은 하나의 학과에 소속 (학과 : 학생 = 1 : N)
  - 과목은 한 명의 교수가 담당 (교수 : 과목 = 1 : N)
  - 학생과 과목은 다대다 관계 → 수강신청(enrollment) 교차 테이블로 해소
  - 동일 학생이 같은 과목을 중복 수강 불가 (UNIQUE 제약)

## 9. 작업 순서 (요약)

1. `sql/01_ddl.sql` — DB/스키마/테이블 생성 (제약 포함) → DBeaver 실행 확인
2. `sql/02_insert.sql` — 샘플 데이터 → 건수 확인
3. `sql/03_queries.sql` — Q1~Q8 → 결과 정상 확인
4. `erd/academic.dbml` — dbdiagram.io 렌더 + 범례 + PNG Export
5. `report/report.md` — 요구사항 + 스크린샷 채우기 → PDF 변환
