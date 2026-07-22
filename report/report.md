# 학사 관리 시스템 데이터베이스 실습 리포트

## 1. 문제 상황 정의

**배경**

대학 학사 업무에서 학과·교수·학생·과목·수강신청 정보가 흩어져 관리되면 다음 문제가 발생한다.

- 한 학생이 어느 학과 소속인지, 어떤 과목을 수강 중인지 한눈에 파악하기 어렵다.
- 같은 과목을 실수로 중복 수강신청해도 걸러지지 않는다.
- 성적·재학상태(재학/휴학/졸업)가 체계적으로 기록되지 않아 조회·통계가 불가능하다.
- 담당 교수와 과목의 연결이 명확하지 않다.
- 강의실 정원을 초과해 수강신청을 받는 사고가 최근 발생했다.
- 매 학기 신입생이 몇 명 입학했고 어느 학과로 배정되었는지 즉시 집계가 안 되어 신입생 오리엔테이션 준비가 매번 늦어진다.
- 졸업 요건(이수 학점 등)을 충족한 학생을 자동으로 걸러낼 수 없어, 졸업 사정 때마다 전체 학생 성적을 수작업으로 재계산한다.

**해결 목표**

이 정보들을 관계형 데이터베이스로 통합하여 무결성(중복·잘못된 값 방지)을 보장하고, 필요한 조회·통계를 SQL로 즉시 얻을 수 있게 한다.

---

## 2. 요구사항 정의

### 2.1 기능 요구사항

| 번호 | 내용 |
|------|------|
| FR1 | 학과 정보를 등록·조회한다 |
| FR2 | 교수를 학과에 소속시켜 등록한다 |
| FR3 | 학생을 학과에 소속시켜 등록하고 재학상태를 관리한다 |
| FR4 | 과목을 개설하고 담당 교수·정원을 지정한다 |
| FR5 | 학생이 과목을 수강신청하고 성적을 기록한다 |
| FR6 | 조건별 조회·통계를 제공한다 (재학생 목록, 성적 등급, 수강 인원 등) |
| FR7 | 학기/연도별 신입생 목록을 조회하고 학과별 신입생 수를 집계한다 |
| FR8 | 학생별 총 이수학점을 기준으로 졸업 요건 충족 여부를 판별한다 |
| FR9 | (선택) 과목별 정원 대비 수강 여석·마감 여부를 조회한다 |
| FR10 | (선택) 학생별 학점 가중 평점(GPA, 4.5 스케일)을 산출한다 |

### 2.2 데이터 요구사항 (관계 규칙)

| 번호 | 내용 | 관계 |
|------|------|------|
| DR1 | 학생은 반드시 하나의 학과에 속한다 | 학과 : 학생 = 1 : N |
| DR2 | 교수는 반드시 하나의 학과에 속한다 | 학과 : 교수 = 1 : N |
| DR3 | 과목은 한 명의 교수가 담당한다 | 교수 : 과목 = 1 : N |
| DR4 | 학생과 과목은 다대다이며 수강신청으로 해소한다 | 학생 : 과목 = N : M |

### 2.3 제약 요구사항

| 번호 | 내용 | 구현 |
|------|------|------|
| CR1 | 동일 학생이 같은 과목을 중복 수강 불가 | UNIQUE(student_id, course_id) |
| CR2 | 재학상태는 {재학, 휴학, 졸업}만 허용 | CHECK |
| CR3 | 교수 직급은 {조교수, 부교수, 정교수}만 허용 | CHECK |
| CR4 | 학점 1~3, 성적 0~100 | CHECK |
| CR5 | 학과명은 중복 불가 | UNIQUE |
| CR6 | 연락처·사무실 전화·성적은 미입력 가능 | NULL 허용 |
| CR7 | 학번(student_no)은 유일하되 PK로 쓰지 않는다 | UNIQUE 일반 컬럼 |
| CR8 | 과목 정원(capacity)은 1 이상이어야 한다 | CHECK (capacity > 0) |

### 2.4 설계 원칙 — 개인정보 비식별키

- 모든 테이블의 기본키(PK)는 개인정보와 무관한 대리키(surrogate key, SERIAL)로 둔다.
- 이름·생년월일·연락처·학번 등 개인 식별 가능 정보는 PK로 삼지 않는다 (노출·연동 시 재식별 위험 최소화).
- 학번처럼 업무상 유일해야 하는 값은 UNIQUE 일반 컬럼으로 표현하고, PK는 내부 대리키가 담당한다.

### 2.5 산정 기준

**성적 등급 환산표 (0~100점 → 9단계 등급 → 4.5 평점)**

| 점수 범위 | 등급 | 평점(GPA) |
|-----------|------|-----------|
| 95 이상 | A+ | 4.5 |
| 90~94 | A0 | 4.0 |
| 85~89 | B+ | 3.5 |
| 80~84 | B0 | 3.0 |
| 75~79 | C+ | 2.5 |
| 70~74 | C0 | 2.0 |
| 65~69 | D+ | 1.5 |
| 60~64 | D0 | 1.0 |
| 60 미만 | F | 0.0 |

**졸업 최소 이수학점**: 130학점.

**이수학점 인정 기준**: `grade IS NOT NULL AND grade >= 60`인 enrollment의 course.credit 합만 이수로 인정한다 (F는 재수강 대상이므로 이수학점에 미산입 — 실제 대학 학사 운영과 동일한 원칙).

**입학 학기 판별 기준** (FR7 신입생 집계용, admission_date는 DATE 컬럼이라 학기 정보가 별도 저장되지 않으므로 월 기준으로 도출): `EXTRACT(MONTH FROM admission_date)`가 1~8월이면 해당 연도 1학기 입학, 9~12월이면 해당 연도 2학기 입학으로 간주한다 (국내 대학 통상 3월/9월 학기 시작 관행).

---

## 3. 실습 환경

| 항목 | 내용 |
|------|------|
| DBMS | PostgreSQL 17.10 (Homebrew) |
| 운영체제 | macOS (Darwin) |
| 접속 도구 | DBeaver |
| 문자 인코딩 | UTF-8 |
| 데이터베이스 | academic_db |
| 스키마 | academic |

**DBeaver 연결 정보**

| 항목 | 값 |
|------|-----|
| Host | localhost |
| Port | 5432 |
| Database | academic_db |
| Username | iin-u |

---

## 4. ERD (개체-관계 다이어그램)

![ERD](./screenshots/erd/academic.png)

ERD 우측에 PK/FK 표기, 카디널리티(1 ──< N), 교차 테이블(N:M 해소) 설명을 담은 범례를 포함했다.

**관계 요약**
- 학과 1 : N 교수 / 학과 1 : N 학생 / 교수 1 : N 과목
- 학생 N : M 과목 → 수강신청(enrollment) 교차 테이블로 해소

---

## 5. PostgreSQL 접속 결과

**5.1 DBeaver 연결 성공**

![DBeaver 연결 성공](screenshots/q00_connect.png)

**5.2 데이터베이스·스키마·테이블 생성 확인**

```sql
CREATE DATABASE academic_db;
CREATE SCHEMA academic;
```

`sql/ddl.sql` 실행 후 아래 조회로 5개 테이블이 정상 생성되었음을 확인한다.

```sql
SELECT table_name
FROM information_schema.tables
WHERE table_schema = 'academic'
ORDER BY table_name;
```

![테이블 5개(course, department, enrollment, professor, student) 목록](screenshots/q00_ddl.png)

**샘플 데이터 규모**: department 10건 · professor 10건 · student 12건 · course 10건 · enrollment 16건, 전체 샘플 데이터 58건.

**5.3 제약 조건 포함 DDL 전문**

```sql
DROP TABLE IF EXISTS enrollment CASCADE;
DROP TABLE IF EXISTS course CASCADE;
DROP TABLE IF EXISTS student CASCADE;
DROP TABLE IF EXISTS professor CASCADE;
DROP TABLE IF EXISTS department CASCADE;

-- 학과 테이블
CREATE TABLE department (
    dept_id          SERIAL PRIMARY KEY,
    dept_name        VARCHAR(50) NOT NULL UNIQUE,
    office_phone     VARCHAR(20),
    established_year INT
);

-- 교수 테이블
CREATE TABLE professor (
    prof_id   SERIAL PRIMARY KEY,
    prof_name VARCHAR(30) NOT NULL,
    dept_id   INT NOT NULL REFERENCES department(dept_id),
    title     VARCHAR(10) NOT NULL CHECK (title IN ('조교수','부교수','정교수')),
    hire_date DATE NOT NULL
);

-- 학생 테이블
-- student_id(대리키)를 PK로, 학번(student_no)은 개인정보성 식별자이므로 PK가 아닌 UNIQUE 일반 컬럼
CREATE TABLE student (
    student_id     SERIAL PRIMARY KEY,
    student_no     VARCHAR(10) NOT NULL UNIQUE,
    student_name   VARCHAR(30) NOT NULL,
    dept_id        INT NOT NULL REFERENCES department(dept_id),
    admission_date DATE NOT NULL,
    birth_date     DATE NOT NULL,
    phone          VARCHAR(20),
    status         VARCHAR(10) NOT NULL CHECK (status IN ('재학','휴학','졸업'))
);

-- 과목 테이블
CREATE TABLE course (
    course_id   SERIAL PRIMARY KEY,
    course_name VARCHAR(50) NOT NULL,
    prof_id     INT NOT NULL REFERENCES professor(prof_id),
    credit      INT NOT NULL CHECK (credit BETWEEN 1 AND 3),
    capacity    INT NOT NULL CHECK (capacity > 0),
    semester    VARCHAR(10) NOT NULL
);

-- 수강신청 테이블 (교차 테이블: 학생 × 과목)
CREATE TABLE enrollment (
    enroll_id   SERIAL PRIMARY KEY,
    student_id  INT NOT NULL REFERENCES student(student_id),
    course_id   INT NOT NULL REFERENCES course(course_id),
    enroll_date DATE NOT NULL,
    grade       INT CHECK (grade BETWEEN 0 AND 100),
    UNIQUE (student_id, course_id)
);
```

**5.4 샘플 데이터 입력**

```sql
TRUNCATE enrollment, course, student, professor, department RESTART IDENTITY CASCADE;

-- 학과 데이터 (6~10번은 "각 테이블 10건 이상" 기준 충족용 추가 참조 데이터)
INSERT INTO department (dept_name, office_phone, established_year) VALUES
  ('컴퓨터공학', '02-1234-0001', 1985),
  ('전자공학',   '02-1234-0002', 1980),
  ('경영학',     NULL,           1975),
  ('수학',       '02-1234-0004', 1970),
  ('영문학',     NULL,           1972),
  ('화학',       '02-1234-0006', 1978),
  ('물리학',     NULL,           1968),
  ('기계공학',   '02-1234-0008', 1982),
  ('경제학',     NULL,           1990),
  ('심리학',     '02-1234-0010', 1995);

-- 교수 데이터 (7~10번은 "각 테이블 10건 이상" 기준 충족용 추가 참조 데이터)
INSERT INTO professor (prof_name, dept_id, title, hire_date) VALUES
  ('김철수', 1, '정교수', '2005-03-01'),
  ('이영희', 1, '부교수', '2012-09-01'),
  ('박민수', 2, '조교수', '2018-03-01'),
  ('최지현', 3, '정교수', '2008-03-01'),
  ('정한나', 4, '부교수', '2015-09-01'),
  ('오세훈', 5, '조교수', '2020-03-01'),
  ('한지민', 6, '조교수', '2019-03-01'),
  ('배수지', 7, '정교수', '2000-03-01'),
  ('조인성', 8, '부교수', '2010-09-01'),
  ('김태리', 9, '조교수', '2021-03-01');

-- 학생 데이터
INSERT INTO student (student_no, student_name, dept_id, admission_date, birth_date, phone, status) VALUES
  ('2019001', '홍길동',   1, '2019-03-02', '2000-05-14', '010-1111-0001', '재학'),
  ('2019002', '김유신',   1, '2019-03-02', '2001-07-22', NULL,            '재학'),
  ('2020001', '신사임당', 2, '2020-03-02', '2002-01-30', '010-1111-0003', '재학'),
  ('2020002', '안중근',   2, '2020-09-01', '2001-12-25', '010-1111-0004', '휴학'),
  ('2021001', '강감찬',   3, '2021-03-02', '2003-03-03', NULL,            '재학'),
  ('2021002', '유관순',   4, '2021-03-02', '2004-08-19', '010-1111-0006', '재학'),
  ('2022001', '서재필',   5, '2022-03-02', '2002-09-09', NULL,            '재학'),
  ('2022002', '전형필',   1, '2022-03-02', '2003-10-10', '010-1111-0008', '재학'),
  ('2023001', '윤봉길',   3, '2023-03-02', '2000-02-29', '010-1111-0009', '휴학'),
  ('2018001', '이순신',   2, '2018-03-02', '1999-11-11', '010-1111-0010', '졸업'),
  ('2018002', '나혜석',   4, '2018-09-01', '1999-04-04', '010-1111-0011', '졸업'),
  ('2024001', '김구',     5, '2024-03-02', '2005-06-06', '010-1111-0012', '재학');

-- 과목 데이터 (9~10번은 "각 테이블 10건 이상" 기준 충족용 추가 참조 데이터, 수강신청 없음)
INSERT INTO course (course_name, prof_id, credit, capacity, semester) VALUES
  ('자료구조',       1, 3,  3, '2024-1'),   -- 신청 3/정원 3 → 마감
  ('운영체제',       2, 3, 30, '2024-2'),
  ('회로이론',       3, 3,  2, '2024-1'),   -- 신청 1/정원 2 → 여석 1
  ('경영학원론',     4, 3, 40, '2024-1'),
  ('선형대수',       5, 3,  3, '2024-2'),   -- 신청 3/정원 3 → 마감
  ('영미문학개론',   6, 2, 25, '2025-1'),
  ('데이터베이스',   1, 3,  5, '2025-1'),   -- 신청 3/정원 5 → 여석 2
  ('알고리즘',       2, 3,  2, '2024-2'),   -- 신청 2/정원 2 → 마감
  ('화학개론',       7, 3, 20, '2024-2'),   -- 신청 0/정원 20 → 여석 20
  ('물리학실험',     8, 2, 15, '2025-1');   -- 신청 0/정원 15 → 여석 15

-- 수강신청 데이터
INSERT INTO enrollment (student_id, course_id, enroll_date, grade) VALUES
  ( 1, 1, '2024-03-02', 95),   -- A+
  ( 1, 7, '2025-03-02', NULL), -- 수강중
  ( 2, 1, '2024-03-02', 88),   -- B+
  ( 2, 2, '2024-09-01', 76),   -- C+
  ( 8, 1, '2024-03-02', 55),   -- F
  ( 5, 3, '2024-03-02', 91),   -- A0
  ( 6, 5, '2024-09-01', NULL), -- 수강중
  ( 6, 4, '2024-03-02', 67),   -- D+
  ( 7, 5, '2024-09-01', 73),   -- C0
  ( 9, 5, '2024-09-01', 84),   -- B0
  ( 9, 6, '2025-03-02', NULL), -- 수강중
  ( 3, 7, '2025-03-02', 78),   -- C+
  (10, 7, '2025-03-02', 90),   -- A0
  ( 4, 8, '2024-09-01', 85),   -- B+
  (11, 8, '2024-09-01', 63),   -- D0
  (12, 4, '2024-03-02', 98);   -- A+
```

입력 후 아래 조회로 건수를 확인하였다.
```sql
SELECT 'department' t, count(*) FROM department
UNION ALL SELECT 'professor', count(*) FROM professor
UNION ALL SELECT 'student', count(*) FROM student
UNION ALL SELECT 'course', count(*) FROM course
UNION ALL SELECT 'enrollment', count(*) FROM enrollment;
```

![insert결과](./screenshots/insert갯수.png)

---

## 6. 문항별 실습 결과

### Q1. 재학생 조회 (WHERE + ORDER BY)

```sql
SELECT student_no, student_name, dept_id, status
FROM student
WHERE status = '재학'
ORDER BY dept_id ASC, student_no ASC;
```

![Q1 실행 결과](screenshots/q1.png)

### Q2. 2021년 이후 입학 재학생

```sql
SELECT student_no, student_name, admission_date, status
FROM student
WHERE admission_date >= DATE '2021-01-01'
  AND status = '재학'
ORDER BY admission_date;
```

![Q2 실행 결과](screenshots/q2.png)

### Q3. 연락처 COALESCE 처리

```sql
SELECT student_no, student_name,
       COALESCE(phone, '연락처 미등록') AS phone
FROM student
ORDER BY student_no;
```

![Q3 실행 결과](screenshots/q3.png)

### Q4. 성적 등급 변환

```sql
SELECT e.enroll_id, s.student_name, c.course_name, e.grade,
       CASE WHEN e.grade IS NULL THEN '수강중'
            WHEN e.grade >= 95 THEN 'A+'
            WHEN e.grade >= 90 THEN 'A0'
            WHEN e.grade >= 85 THEN 'B+'
            WHEN e.grade >= 80 THEN 'B0'
            WHEN e.grade >= 75 THEN 'C+'
            WHEN e.grade >= 70 THEN 'C0'
            WHEN e.grade >= 65 THEN 'D+'
            WHEN e.grade >= 60 THEN 'D0'
            ELSE 'F' END AS letter_grade
FROM enrollment e
JOIN student s ON e.student_id = s.student_id
JOIN course  c ON e.course_id  = c.course_id
ORDER BY e.enroll_id;
```

![Q4 실행 결과](screenshots/q4.png)

### Q5. 나이·입학년도·재학년수

```sql
SELECT student_no, student_name, birth_date,
       EXTRACT(YEAR FROM AGE(birth_date))::INT              AS age,
       EXTRACT(YEAR FROM admission_date)::INT               AS admission_year,
       EXTRACT(YEAR FROM AGE(CURRENT_DATE, admission_date))::INT AS years_enrolled
FROM student
ORDER BY student_no;
```

![Q5 실행 결과](screenshots/q5.png)

### Q6. 교수 재직 연수

```sql
SELECT prof_id, prof_name, title, hire_date,
       EXTRACT(YEAR FROM AGE(CURRENT_DATE, hire_date))::INT AS years_of_service
FROM professor
ORDER BY years_of_service DESC;
```

![Q6 실행 결과](screenshots/q6.png)

### Q7. 수강신청 교차 테이블 JOIN

```sql
SELECT s.student_name, d.dept_name, c.course_name,
       p.prof_name AS professor,
       COALESCE(e.grade::text, '미입력') AS grade
FROM enrollment e
JOIN student    s ON e.student_id = s.student_id
JOIN department d ON s.dept_id    = d.dept_id
JOIN course     c ON e.course_id  = c.course_id
JOIN professor  p ON c.prof_id    = p.prof_id
ORDER BY s.student_name, c.course_name;
```

![Q7 실행 결과](screenshots/q7.png)

### Q8. 신입생 목록 + 학과별 집계 (필수)

입학 학기 판별 기준: 1~8월=1학기, 9~12월=2학기 (§2.5 산정 기준).

```sql
-- (8-1) 특정 연도(2019년) 신입생 목록 + 학기 표시
SELECT student_no, student_name, dept_id, admission_date,
       EXTRACT(YEAR FROM admission_date)::INT AS admission_year,
       CASE WHEN EXTRACT(MONTH FROM admission_date) <= 8 THEN 1 ELSE 2 END AS admission_semester
FROM student
WHERE EXTRACT(YEAR FROM admission_date) = 2019
ORDER BY dept_id, student_no;
```

![Q8-1 실행 결과](screenshots/q8-1.png)

```sql
-- (8-2) 학과별 신입생 수 집계 (연도별)
SELECT d.dept_name,
       EXTRACT(YEAR FROM s.admission_date)::INT AS admission_year,
       COUNT(*) AS freshman_count
FROM student s
JOIN department d ON s.dept_id = d.dept_id
GROUP BY d.dept_name, EXTRACT(YEAR FROM s.admission_date)
ORDER BY admission_year, d.dept_name;
```

![Q8-2 실행 결과](screenshots/q8-2.png)

### Q9. 졸업요건 판별 (필수)

이수학점 = `grade IS NOT NULL AND grade >= 60` 인 enrollment의 credit 합 (F는 이수 미인정, §2.5 산정 기준).

> 본 실습 데이터는 과목 카탈로그가 10개(최대 취득 가능 총학점 약 28점)로 축소되어 있어 130학점 기준을 실제로 충족하는 학생은 나타나지 않는다. 이는 정상이며, CASE 로직 자체(충족/미충족 분기)가 올바르게 동작하는지가 검증 대상이다.

```sql
SELECT s.student_no, s.student_name,
       COALESCE(SUM(c.credit) FILTER (WHERE e.grade IS NOT NULL AND e.grade >= 60), 0) AS 이수학점,
       CASE WHEN COALESCE(SUM(c.credit) FILTER (WHERE e.grade IS NOT NULL AND e.grade >= 60), 0) >= 130
            THEN '졸업대상'
            ELSE '미충족' END AS 졸업요건
FROM student s
LEFT JOIN enrollment e ON s.student_id = e.student_id
LEFT JOIN course c ON e.course_id = c.course_id
GROUP BY s.student_id, s.student_no, s.student_name
ORDER BY 이수학점 DESC, s.student_no;
```

![Q9 실행 결과](screenshots/q9.png)

### Q10. JOIN + 집계 (선택)

```sql
-- (10-1) 과목별 수강 인원
SELECT c.course_name, COUNT(e.enroll_id) AS enrolled_count
FROM course c
LEFT JOIN enrollment e ON c.course_id = e.course_id
GROUP BY c.course_name
ORDER BY enrolled_count DESC, c.course_name;
```

![Q10-1 실행 결과](screenshots/q10-1.png)

```sql
-- (10-2) 학과별 재학생 수
SELECT d.dept_name, COUNT(s.student_id) AS enrolled_students
FROM department d
LEFT JOIN student s ON d.dept_id = s.dept_id AND s.status = '재학'
GROUP BY d.dept_name
ORDER BY enrolled_students DESC, d.dept_name;
```

![Q10-2 실행 결과](screenshots/q10-2.png)

### Q11. 수강 여석·마감 여부 (선택)

```sql
SELECT c.course_name, c.capacity AS 정원,
       COUNT(e.enroll_id) AS 신청인원,
       c.capacity - COUNT(e.enroll_id) AS 여석,
       CASE WHEN c.capacity - COUNT(e.enroll_id) <= 0 THEN '마감'
            ELSE '신청가능' END AS 신청상태
FROM course c
LEFT JOIN enrollment e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name, c.capacity
ORDER BY 여석 ASC, c.course_name;
```

![Q11 실행 결과](screenshots/q11.png)

### Q12. 학생별 평점 GPA (선택)

성적이 입력된 과목만 반영한다.

```sql
SELECT s.student_no, s.student_name,
       SUM(c.credit) AS 취득학점,
       ROUND(
         SUM(
           CASE WHEN e.grade >= 95 THEN 4.5
                WHEN e.grade >= 90 THEN 4.0
                WHEN e.grade >= 85 THEN 3.5
                WHEN e.grade >= 80 THEN 3.0
                WHEN e.grade >= 75 THEN 2.5
                WHEN e.grade >= 70 THEN 2.0
                WHEN e.grade >= 65 THEN 1.5
                WHEN e.grade >= 60 THEN 1.0
                ELSE 0 END * c.credit
         ) / SUM(c.credit), 2) AS gpa
FROM enrollment e
JOIN student s ON e.student_id = s.student_id
JOIN course  c ON e.course_id  = c.course_id
WHERE e.grade IS NOT NULL
GROUP BY s.student_id, s.student_no, s.student_name
ORDER BY gpa DESC;
```

![Q12 실행 결과](screenshots/q12.png)
