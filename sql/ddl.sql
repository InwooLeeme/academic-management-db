--
-- ddl.sql : 학사 관리 시스템 DDL
--

DROP DATABASE IF EXISTS academic_db;
CREATE DATABASE academic_db;

\c academic_db

CREATE SCHEMA IF NOT EXISTS academic;
SET search_path TO academic;

DROP TABLE IF EXISTS enrollment CASCADE;
DROP TABLE IF EXISTS course CASCADE;
DROP TABLE IF EXISTS student CASCADE;
DROP TABLE IF EXISTS professor CASCADE;
DROP TABLE IF EXISTS department CASCADE;

-- 학과
CREATE TABLE department (
    dept_id          SERIAL PRIMARY KEY,
    dept_name        VARCHAR(50) NOT NULL UNIQUE,
    office_phone     VARCHAR(20),
    established_year INT
);

-- 교수
CREATE TABLE professor (
    prof_id   SERIAL PRIMARY KEY,
    prof_name VARCHAR(30) NOT NULL,
    dept_id   INT NOT NULL REFERENCES department(dept_id),
    title     VARCHAR(10) NOT NULL CHECK (title IN ('조교수','부교수','정교수')),
    hire_date DATE NOT NULL
);

-- 학생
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

-- 과목
CREATE TABLE course (
    course_id   SERIAL PRIMARY KEY,
    course_name VARCHAR(50) NOT NULL,
    prof_id     INT NOT NULL REFERENCES professor(prof_id),
    credit      INT NOT NULL CHECK (credit BETWEEN 1 AND 3),
    capacity    INT NOT NULL CHECK (capacity > 0),
    semester    VARCHAR(10) NOT NULL
);

-- 수강신청
CREATE TABLE enrollment (
    enroll_id   SERIAL PRIMARY KEY,
    student_id  INT NOT NULL REFERENCES student(student_id),
    course_id   INT NOT NULL REFERENCES course(course_id),
    enroll_date DATE NOT NULL,
    grade       INT CHECK (grade BETWEEN 0 AND 100),
    UNIQUE (student_id, course_id)
);
