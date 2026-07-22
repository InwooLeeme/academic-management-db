# 학사 관리 시스템 DB 설계 (Spec)

작성일: 2026-07-22
대상 과제: PostgreSQL 종합 실습 — 학사 관리 시스템 ERD 설계 및 DDL/DML 실습

설계 순서: **문제 상황 정의 → 요구사항 정의 → 개념적 설계(ERD) → 논리적/물리적 설계(테이블·DDL)**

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

## 2. 문제 상황 정의 (Problem Definition)

**배경**: 대학 학사 업무에서 학과·교수·학생·과목·수강신청 정보가 흩어져 관리되면 다음 문제가 발생한다.
- 한 학생이 어느 학과 소속인지, 어떤 과목을 수강 중인지 한눈에 파악하기 어렵다.
- 같은 과목을 실수로 중복 수강신청해도 걸러지지 않는다.
- 성적·재학상태(재학/휴학/졸업)가 체계적으로 기록되지 않아 조회·통계가 불가능하다.
- 담당 교수와 과목의 연결이 명확하지 않다.

**해결 목표**: 이 정보들을 관계형 DB로 통합해 무결성(중복·잘못된 값 방지)을 보장하고, 필요한 조회·통계를 SQL로 즉시 얻을 수 있게 한다.

## 3. 요구사항 정의 (Requirements)

문제로부터 시스템이 반드시 해야 할 것을 기능/데이터/제약으로 분해한다. 각 항목은 이후 설계(ERD·DDL)의 근거가 된다.

### 3.1 기능 요구사항 (Functional)
- FR1. 학과 정보를 등록·조회한다.
- FR2. 교수를 학과에 소속시켜 등록한다.
- FR3. 학생을 학과에 소속시켜 등록하고 재학상태를 관리한다.
- FR4. 과목을 개설하고 담당 교수를 지정한다.
- FR5. 학생이 과목을 수강신청하고 성적을 기록한다.
- FR6. 조건별 조회·통계를 제공한다 (재학생 목록, 성적 등급, 수강 인원 등).
- FR7. (JUMP풍) 과목별 정원 대비 수강 여석·마감 여부를 조회한다.
- FR8. (JUMP풍) 학생별 학점 가중 평점(GPA, 4.5 스케일)을 산출한다.

### 3.2 데이터 요구사항 (관계 규칙 → ERD 근거)
- DR1. 학생은 반드시 하나의 학과에 속한다 → 학과 : 학생 = 1 : N
- DR2. 교수는 반드시 하나의 학과에 속한다 → 학과 : 교수 = 1 : N
- DR3. 과목은 한 명의 교수가 담당한다 → 교수 : 과목 = 1 : N
- DR4. 한 학생은 여러 과목을, 한 과목은 여러 학생을 가진다 → 학생 : 과목 = N : M → 교차 엔티티 **수강신청(enrollment)** 도입

### 3.3 제약 요구사항 (무결성 규칙 → DDL 제약 근거)
- CR1. 동일 학생이 같은 과목을 중복 수강 불가 → `UNIQUE(student_id, course_id)`
- CR2. 재학상태는 {재학, 휴학, 졸업}만 허용 → `CHECK`
- CR3. 교수 직급은 {조교수, 부교수, 정교수}만 허용 → `CHECK`
- CR4. 학점은 1~3, 성적은 0~100 → `CHECK`
- CR5. 학과명은 중복 불가 → `UNIQUE`
- CR6. 연락처·사무실 전화·성적은 미입력 가능 → `NULL` 허용 (COALESCE 데모 근거)
- CR7. 학번(student_no)은 표시용 식별자로 유일하되 PK로 쓰지 않는다 → `UNIQUE` 일반 컬럼

### 3.4 설계 원칙 — 개인정보 비(非)식별키
- 모든 테이블의 PK는 개인정보와 무관한 대리키(surrogate key, SERIAL)로 둔다.
- 이름·생년월일·연락처·학번 등 개인 식별 가능 정보는 PK로 삼지 않는다 (노출·연동 시 재식별 위험 최소화).
- 학번처럼 업무상 유일해야 하는 값은 UNIQUE 일반 컬럼으로 표현하고 PK는 내부 대리키가 담당한다.

## 4. 환경

- PostgreSQL 17.10 (Homebrew), 로컬 실행 중, 접속 계정 `iin-u`, 인코딩 UTF8
- ERD 도구: dbdiagram.io (DBML)
- 실행/스크린샷: DBeaver

## 5. 산출 구조

```
academic-management-db/
├─ sql/ddl.sql        # CREATE DATABASE/SCHEMA/TABLE (제약 조건 포함)
├─ sql/insert.sql     # 샘플 데이터 (각 테이블 10건+)
├─ sql/queries.sql    # 문항별 조회 쿼리 (WHERE/COALESCE/CASE/날짜/JOIN)
├─ erd/academic.dbml     # dbdiagram.io 붙여넣기용 + 범례
└─ report/report.md      # 요구사항 + 스크린샷 자리 → PDF 변환
```

## 6. 데이터베이스 / 스키마

- 데이터베이스: `academic_db`
- 스키마: `academic`
- 재실행 대비: 스크립트는 초기화 후 재실행 가능해야 함 (`DROP TABLE IF EXISTS ... CASCADE` 를 FK 안전 순서로, 데이터 리셋은 `TRUNCATE ... RESTART IDENTITY CASCADE`)

## 7. 개념적 설계 — 요구사항으로부터 도출

3.2 데이터 요구사항과 3.3 제약 요구사항이 그대로 설계로 이어진다 (추적성).

```
DR1, DR2 (1:N) → department ↔ professor / student 에 FK dept_id
DR3      (1:N) → course.prof_id FK
DR4      (N:M) → enrollment 교차 테이블 (student_id + course_id FK)
CR1~CR6        → 각 테이블의 UNIQUE / CHECK / NULL 허용 제약
```

관계 개요:

```
학과 department ──┬── 교수 professor ──── 과목 course
                  └── 학생 student ──── 수강신청 enrollment ──── 과목 course
                                        (교차 테이블: 학생 × 과목, 다대다 해소)
```

## 8. 논리적/물리적 설계 (5개 테이블)

각 컬럼 우측에 근거가 되는 요구사항 ID를 표기한다.

### 8.1 department (학과)
| 컬럼 | 타입 | 제약 | 근거 |
|------|------|------|------|
| dept_id | SERIAL | PK | |
| dept_name | VARCHAR | NOT NULL, UNIQUE | CR5 |
| office_phone | VARCHAR | NULL 허용 | CR6 |
| established_year | INT | | |

### 8.2 professor (교수)
| 컬럼 | 타입 | 제약 | 근거 |
|------|------|------|------|
| prof_id | SERIAL | PK | |
| prof_name | VARCHAR | NOT NULL | |
| dept_id | INT | FK → department(dept_id) | DR2 |
| title | VARCHAR | CHECK (조교수/부교수/정교수) | CR3 |
| hire_date | DATE | NOT NULL | 날짜 함수 데모 |

### 8.3 student (학생)
| 컬럼 | 타입 | 제약 | 근거 |
|------|------|------|------|
| student_id | SERIAL | PK (내부 대리키, 비노출) | 3.4 원칙 |
| student_no | VARCHAR | NOT NULL, UNIQUE (표시용 학번, 예: '2024001') | CR7 |
| student_name | VARCHAR | NOT NULL | |
| dept_id | INT | FK → department(dept_id) | DR1 |
| admission_date | DATE | NOT NULL | 날짜 함수 데모 |
| birth_date | DATE | NOT NULL | 날짜 함수 데모 |
| phone | VARCHAR | NULL 허용 | CR6 |
| status | VARCHAR | CHECK (재학/휴학/졸업) | CR2 |

### 8.4 course (과목)
| 컬럼 | 타입 | 제약 | 근거 |
|------|------|------|------|
| course_id | SERIAL | PK | |
| course_name | VARCHAR | NOT NULL | |
| prof_id | INT | FK → professor(prof_id) | DR3 |
| credit | INT | CHECK (1 ~ 3) | CR4 |
| capacity | INT | NOT NULL, CHECK (> 0) (수강 정원) | FR7 |
| semester | VARCHAR | 예: '2024-1' (WHERE 필터용) | |

### 8.5 enrollment (수강신청) — 교차 테이블
| 컬럼 | 타입 | 제약 | 근거 |
|------|------|------|------|
| enroll_id | SERIAL | PK | |
| student_id | INT | FK → student(student_id) | DR4 |
| course_id | INT | FK → course(course_id) | DR4 |
| enroll_date | DATE | NOT NULL | |
| grade | INT | NULL 허용, CHECK 0~100 | CR4, CR6 |
| — | — | **UNIQUE (student_id, course_id)** | CR1 |

## 9. 샘플 데이터 계획 (각 10건+, 데모 의도적 설계)

INSERT 순서: department → professor → student → course → enrollment (FK 안전 순서)

| 테이블 | 건수 | 의도적으로 심는 값 |
|--------|------|-------------------|
| department | 5 | 컴퓨터공학·전자공학·경영학·수학·영문학. office_phone 1~2개 NULL |
| professor | 6 | title 조교수/부교수/정교수 골고루, hire_date 2005~2020 분산 |
| student | 12 | status 재학 8·휴학 2·졸업 2, admission_date 2018~2024 분산, birth_date 다양, phone 3명 NULL |
| course | 8 | credit 1~3 혼합, capacity 일부 정원=신청인원(마감)으로 여석 0 연출, semester 혼합 |
| enrollment | 16 | 학생×과목 다양 조합, grade 일부 NULL(수강중), 나머지 0~100 분산 |

## 10. 문항별 쿼리 세트 (리포트 문항 = 스크린샷 짝)

| 문항 | 실습 항목 | 쿼리 내용 | 검증 요구사항 |
|------|-----------|----------|--------------|
| Q1 | WHERE + ORDER BY | 재학생(status='재학')을 학과·학번 오름차순 조회 | FR6 |
| Q2 | WHERE 복합 조건 | 2021년 이후 입학 + 재학 상태 필터 | FR6 |
| Q3 | COALESCE | 학생 연락처, NULL이면 '연락처 미등록' 출력 | CR6 |
| Q4 | CASE WHEN | grade 점수 → A/B/C/D/F 등급 컬럼 | FR5 |
| Q5 | 날짜 함수 | AGE(birth_date) 나이, EXTRACT 입학년도, 재학 경과년수 | FR6 |
| Q6 | 날짜 함수 2 | 교수 hire_date 기준 재직 연수 계산·정렬 | FR6 |
| Q7 | 교차 테이블 JOIN | enrollment ⋈ student ⋈ course ⋈ professor | DR4, FR6 |
| Q8 | JOIN + 집계 (선택/가점) | 과목별 수강 인원, 학과별 재학생 수 GROUP BY | FR6 |
| Q9 | JUMP풍 · 집계 + CASE | 과목별 정원·신청인원·여석·마감여부 | FR7 |
| Q10 | JUMP풍 · CASE + 가중집계 | 학생별 학점 가중 평점(GPA, 4.5 스케일) | FR8 |

과제 최소 요구는 Q1~Q7. Q8~Q10은 가점 성격(Q9·Q10은 JUMP풍 학사 기능).

## 11. 제출물 워크플로우

### 11.1 제출물 1 — ERD (dbdiagram.io)
1. `erd/academic.dbml` 작성 → dbdiagram.io 붙여넣기
2. 테이블 배치 드래그로 관계선 겹침 제거 (배치 가이드 제공)
3. 범례 박스 추가: PK/FK 표기, `1 ──< N` 카디널리티, NOT NULL/UNIQUE 설명
4. PNG Export → 리포트 삽입

### 11.2 제출물 2 — 리포트 PDF (구성 순서)
1. **1. 문제 상황 정의** (§2)
2. **2. 요구사항 정의** (§3 기능/데이터/제약)
3. **3. ERD** (제출물 1 이미지)
4. **4. PostgreSQL 접속 결과** — DBeaver 연결 + CREATE DATABASE/SCHEMA 스크린샷
5. **5. 문항별 실습 결과** — Q1~Q8 각각 SQL 블록 + DBeaver 결과 스크린샷
6. DBeaver에서 ddl→insert→queries 순서 실행하며 스크린샷 캡처 후 Markdown → PDF 변환

## 12. 작업 순서 (요약)

1. `sql/ddl.sql` — DB/스키마/테이블 생성 (제약 포함) → DBeaver 실행 확인
2. `sql/insert.sql` — 샘플 데이터 → 건수 확인
3. `sql/queries.sql` — Q1~Q8 → 결과 정상 확인
4. `erd/academic.dbml` — dbdiagram.io 렌더 + 범례 + PNG Export
5. `report/report.md` — 문제정의 + 요구사항 + 스크린샷 채우기 → PDF 변환
