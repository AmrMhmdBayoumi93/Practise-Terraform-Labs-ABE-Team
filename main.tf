#############################################################
# Terraform & Provider
#############################################################

terraform {
  required_version = ">= 1.6"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-2"
}

#############################################################
# Get Latest Amazon Linux 2023 AMI
#############################################################

data "aws_ami" "amazon_linux" {
  most_recent = true

  owners = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023*-x86_64"]
  }
}

#############################################################
# VPC
#############################################################

resource "aws_vpc" "main" {

  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true

  tags = {
    Name = "Amr-Bary-Eslam-VPC"
  }

}

#############################################################
# Internet Gateway
#############################################################

resource "aws_internet_gateway" "igw" {

  vpc_id = aws_vpc.main.id

  tags = {
    Name = "Main-IGW"
  }

}

#############################################################
# Public Subnet
#############################################################

resource "aws_subnet" "public" {

  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "us-east-2a"
  map_public_ip_on_launch = true

  tags = {
    Name = "Public-Subnet"
  }

}

#############################################################
# Private Subnet A
#############################################################

resource "aws_subnet" "private_a" {

  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.2.0/24"
  availability_zone = "us-east-2a"

  tags = {
    Name = "Private-A"
  }

}

#############################################################
# Private Subnet B
#############################################################

resource "aws_subnet" "private_b" {

  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.3.0/24"
  availability_zone = "us-east-2b"

  tags = {
    Name = "Private-B"
  }

}

#############################################################
# Public Route Table
#############################################################

resource "aws_route_table" "public" {

  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }

  tags = {
    Name = "Public-RT"
  }

}

resource "aws_route_table_association" "public" {

  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id

}

#############################################################
# Security Group - Web
#############################################################

resource "aws_security_group" "web_sg" {

  name   = "web-sg"
  vpc_id = aws_vpc.main.id

  ingress {

    from_port = 22
    to_port   = 22
    protocol  = "tcp"

    cidr_blocks = ["0.0.0.0/0"]

  }

  ingress {

    from_port = 80
    to_port   = 80
    protocol  = "tcp"

    cidr_blocks = ["0.0.0.0/0"]

  }

  ingress {

    from_port = 8080
    to_port   = 8080
    protocol  = "tcp"

    cidr_blocks = ["0.0.0.0/0"]

  }

  egress {

    from_port = 0
    to_port   = 0
    protocol  = "-1"

    cidr_blocks = ["0.0.0.0/0"]

  }

}

#############################################################
# Security Group - Database
#############################################################

resource "aws_security_group" "db_sg" {

  name   = "db-sg"
  vpc_id = aws_vpc.main.id

  ingress {

    from_port = 3306
    to_port   = 3306
    protocol  = "tcp"

    security_groups = [
      aws_security_group.web_sg.id
    ]

  }

  egress {

    from_port = 0
    to_port   = 0
    protocol  = "-1"

    cidr_blocks = ["0.0.0.0/0"]

  }

}

#############################################################
# EC2
#############################################################

resource "aws_instance" "web" {

  ami                    = data.aws_ami.amazon_linux.id
  instance_type          = "t2.micro"

  subnet_id = aws_subnet.public.id

  vpc_security_group_ids = [
    aws_security_group.web_sg.id
  ]

  user_data = <<EOF
#!/bin/bash
dnf update -y
dnf install docker -y
systemctl enable docker
systemctl start docker
EOF

  tags = {
    Name = "Docker-EC2"
  }

}

#############################################################
# EBS
#############################################################

resource "aws_ebs_volume" "web" {

  availability_zone = "us-east-2a"

  size = 10

  type = "gp3"

}

resource "aws_volume_attachment" "attach" {

  device_name = "/dev/sdf"

  volume_id = aws_ebs_volume.web.id

  instance_id = aws_instance.web.id

}

#############################################################
# DB Subnet Group
#############################################################

resource "aws_db_subnet_group" "main" {

  name = "mysql-subnet-group"

  subnet_ids = [

    aws_subnet.private_a.id,
    aws_subnet.private_b.id

  ]

}

#############################################################
# RDS MySQL
#############################################################

resource "aws_db_instance" "mysql" {

  identifier = "mysql-db"

  allocated_storage = 20

  engine = "mysql"

  engine_version = "8.0"

  instance_class = "db.t3.micro"

  db_name = "mydatabase"

  username = "admin"

  password = "SuperSecretPassword123!"

  skip_final_snapshot = true

  publicly_accessible = false

  db_subnet_group_name = aws_db_subnet_group.main.name

  vpc_security_group_ids = [

    aws_security_group.db_sg.id

  ]

}