provider "aws" {
    region = "us-east-1"  
}
#grupo para instancias
resource "aws_security_group" "grupo-para-instancias" {
    name = "grupo-para-instancias-SG-EC2"
    description = "grupo para reglas e/s de instancias"
    vpc_id = "vpc-0faef9fe8b4a0ada4"
}
#grupo para alb
resource "aws_security_group" "grupo-para-alb" {
    name = "grupo-para-SG-ELB"
    description = "grupo para reglas e/s de alb"
    vpc_id = "vpc-0faef9fe8b4a0ada4"
}

# Reglas para las instancias
# Reglas de entrada
# http
resource "aws_vpc_security_group_ingress_rule" "instancias-regla-http" {
    security_group_id = aws_security_group.grupo-para-instancias.id
    ip_protocol = "tcp"
    from_port = 80
    to_port = 80
    referenced_security_group_id = aws_security_group.grupo-para-alb.id
}
# Salida
# todo internet
resource "aws_vpc_security_group_egress_rule" "regla-para-todo-internet-instancias" {
    security_group_id = aws_security_group.grupo-para-instancias.id
    ip_protocol = "-1"
    cidr_ipv4 = "0.0.0.0/0"
}

# Regla de EBL
# http
resource "aws_vpc_security_group_ingress_rule" "instancias-regla-http-alb" {
    security_group_id = aws_security_group.grupo-para-alb.id
    ip_protocol = "tcp"
    from_port = 80
    to_port = 80
    cidr_ipv4 = "0.0.0.0/0"
}
# Salida
resource "aws_vpc_security_group_egress_rule" "instancias-regla-http-alb" {
    security_group_id = aws_security_group.grupo-para-alb.id
    ip_protocol = "tcp"
    from_port = 80
    to_port = 80
    referenced_security_group_id = aws_security_group.grupo-para-instancias.id
}

# creacion de la AMI
resource "aws_instance" "instancias-amazon-ec2" {
    ami = "ami-00be561c77abfcb70"
    instance_type = "t3.medium"
    key_name = "mi-primera-llaves-dl"
    count = 3
    vpc_security_group_ids = [aws_security_group.grupo-para-instancias.id]
    tags = {
      Name = "AZ ${count.index + 1}"
    }
      user_data = <<-USER_DATA
      #!/bin/bash

      # Actualizar e instalar Apache
      dnf update -y
      dnf install -y httpd
      dnf install -y git

      # Habilitar e iniciar Apache
      systemctl enable --now httpd

      #copiar git
      git clone https://github.com/edison-89/app-web-cloud.git /temp/carpetaExtra cp -r /temp/carpetaExtra/app-web-cloud/* /var/www/html

      # Obtener informacion de la instancia
      HOSTNAME=$(hostname)
      sed -i "s/HOSTNAME/$(hostname)/g" /var/www/html/index.html

      USER_DATA
}

# creacion del alb
resource "aws_lb" "mi-alb" {
    name = "mi-alb-prueba"
    internal = false
    load_balancer_type = "application"
    ip_address_type = "ipv4"
    subnets = ["subnet-0390ef741704dea8b",
                "subnet-071d8f1e35ebd693f",
                "subnet-0e45b1d4fadca12b1",
                "subnet-0afec4937000a6266",
                "subnet-0c76c2051e22650da",
                "subnet-074bb24fb8af61731"]
    security_groups = [aws_security_group.grupo-para-alb.id]
    tags = {
      Name = "mi-balanceador-de-carga-prueba"
    }
}
#creacion del target group
resource "aws_lb_target_group" "mi-target-para-elb" {
    name = "traget-group-para-balanceador"
    port = 80
    protocol = "HTTP"
    protocol_version = "HTTP1"
    target_type = "instance"
    vpc_id = "vpc-0faef9fe8b4a0ada4"
    load_balancing_algorithm_type = "round_robin"
    health_check {
      enabled = true
      protocol = "HTTP"
      port = 80
      path = "/"
      interval = 30
      timeout = 5
      healthy_threshold = 2
      unhealthy_threshold = 2
      matcher = "200"
    }
    tags = {
      Name = "target-group-para-el-balanceador"
    }
}
# asociamos las instancias al alb
resource "aws_lb_target_group_attachment" "asociacion-instancia-alb" {
    count = 3
    target_group_arn = aws_lb_target_group.mi-target-para-elb.arn
    target_id = aws_instance.instancias-amazon-ec2[count.index].id
    port = 80
}
# listerner
resource "aws_lb_listener" "asociacion-instancia-alb" {
    load_balancer_arn = aws_lb.mi-alb.arn
    protocol = "HTTP"
    port = 80
    default_action {
        type = "forward"
        target_group_arn = aws_lb_target_group.mi-target-para-elb.arn
    }
}