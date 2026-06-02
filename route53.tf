resource "aws_route53_record" "api" {
  zone_id = var.route53_api_zone_id
  name    = var.api_domain_name
  type    = "A"
  ttl     = 300
  records = [aws_eip.api_eip.public_ip]
}
