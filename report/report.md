# 학사 관리 시스템 데이터베이스 실습 리포트

> 작성 안내: 아래 텍스트는 Word/HWP에 그대로 복사해 사용하세요.
> - **SQL문**은 텍스트로 붙이고(고정폭 글꼴 + 회색 음영 권장)
> - `〔📷 스크린샷: ...〕` 표시된 자리에는 DBeaver 실행 결과 화면을 캡처해 넣으세요.
> - 제출 시 이 안내 줄은 삭제하세요.

---

## 1. 문제 상황 정의

**배경**
대학 학사 업무에서 학과·교수·학생·과목·수강신청 정보가 흩어져 관리되면 다음 문제가 발생한다.

- 한 학생이 어느 학과 소속인지, 어떤 과목을 수강 중인지 한눈에 파악하기 어렵다.
- 같은 과목을 실수로 중복 수강신청해도 걸러지지 않는다.
- 성적·재학상태(재학/휴학/졸업)가 체계적으로 기록되지 않아 조회·통계가 불가능하다.
- 담당 교수와 과목의 연결이 명확하지 않다.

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
| FR4 | 과목을 개설하고 담당 교수를 지정한다 |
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

### 2.3 제약 요구사항 (무결성 규칙)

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

### 2.4 설계 원칙 — 개인정보 비(非)식별키

- 모든 테이블의 기본키(PK)는 개인정보와 무관한 대리키(surrogate key, SERIAL)로 둔다.
- 이름·생년월일·연락처·학번 등 개인 식별 가능 정보는 PK로 삼지 않는다 (노출·연동 시 재식별 위험 최소화).
- 학번처럼 업무상 유일해야 하는 값은 UNIQUE 일반 컬럼으로 표현하고, PK는 내부 대리키가 담당한다.

### 2.5 산정 기준

**성적 등급 환산표 (0~100점 → 9단계 등급 → 4.5 스케일 평점)**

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

**입학 학기 판별 기준** (FR7 신입생 집계용, `admission_date`는 DATE 컬럼이라 학기 정보가 별도 저장되지 않으므로 월 기준으로 도출): `EXTRACT(MONTH FROM admission_date)`가 1~8월이면 해당 연도 1학기 입학, 9~12월이면 해당 연도 2학기 입학으로 간주한다 (국내 대학 통상 3월/9월 학기 시작 관행).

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

〔📷 스크린샷: dbdiagram.io에서 Export한 ERD 이미지 (범례 포함)〕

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

---

## 6. 문항별 실습 결과

> 아래 쿼리는 `SET search_path TO academic;` 실행 이후를 전제로 하며, `sql/queries.sql`의 내용과 동일하다.

### Q1. 재학생 조회 (WHERE + ORDER BY)

```sql
SELECT student_no, student_name, dept_id, status
FROM student
WHERE status = '재학'
ORDER BY dept_id ASC, student_no ASC;
```

![Q1 실행 결과](screenshots/q1.png)

### Q2. 2021년 이후 입학 재학생 (복합 WHERE)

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

### Q4. 성적 등급 변환 (CASE WHEN, 9단계 등급)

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

### Q5. 나이·입학년도·재학년수 (날짜 함수)

```sql
SELECT student_no, student_name, birth_date,
       EXTRACT(YEAR FROM AGE(birth_date))::INT              AS age,
       EXTRACT(YEAR FROM admission_date)::INT               AS admission_year,
       EXTRACT(YEAR FROM AGE(CURRENT_DATE, admission_date))::INT AS years_enrolled
FROM student
ORDER BY student_no;
```

![Q5 실행 결과](screenshots/q5.png)

### Q6. 교수 재직 연수 (날짜 함수)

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

### Q8. 신입생 목록 + 학과별 집계 (신입생 집계, 필수)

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

> 본 실습 데이터는 과목 카탈로그가 8개(최대 취득 가능 총학점 약 23점)로 축소되어 있어 130학점 기준을 실제로 충족하는 학생은 나타나지 않는다. 이는 정상이며, CASE 로직 자체(충족/미충족 분기)가 올바르게 동작하는지가 검증 대상이다.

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

### Q12. 학생별 평점 GPA (4.5 스케일, 선택)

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
