variable "domain_name" {
  description = "Root domain name"
  type        = string
  default     = "tengdevops.shop"
}

# ==============================================================================
# 1. ROUTE 53 PUBLIC HOSTED ZONE
# ==============================================================================
resource "aws_route53_zone" "main" {
  name = var.domain_name

  tags = {
    Name = "${var.environment}-hosted-zone"
  }
}

# ==============================================================================
# 2. ACM SSL CERTIFICATE (Wildcard covers root + www)
# ==============================================================================
resource "aws_acm_certificate" "cert" {
  domain_name               = var.domain_name
  subject_alternative_names = ["*.${var.domain_name}"]
  validation_method         = "DNS"

  lifecycle {
    create_before_destroy = true
  }

  tags = {
    Name = "${var.environment}-ssl-cert"
  }
}

# Automatically create DNS validation records in Route 53
resource "aws_route53_record" "cert_validation" {
  for_each = {
    for dvo in aws_acm_certificate.cert.domain_validation_options : dvo.domain_name => {
      name   = dvo.resource_record_name
      record = dvo.resource_record_value
      type   = dvo.resource_record_type
    }
  }

  allow_overwrite = true
  name            = each.value.name
  records         = [each.value.record]
  ttl             = 60
  type            = each.value.type
  zone_id         = aws_route53_zone.main.zone_id
}

# Wait until AWS finishes issuing the SSL certificate
resource "aws_acm_certificate_validation" "cert" {
  certificate_arn         = aws_acm_certificate.cert.arn
  validation_record_fqdns = [for record in aws_route53_record.cert_validation : record.fqdn]
}

# ==============================================================================
# 3. ALIAS A RECORDS (Point root & www -> ALB)
# ==============================================================================
resource "aws_route53_record" "root_a" {
  zone_id = aws_route53_zone.main.zone_id
  name    = var.domain_name
  type    = "A"

  alias {
    name                   = aws_lb.wordpress.dns_name
    zone_id                = aws_lb.wordpress.zone_id
    evaluate_target_health = true
  }
}

resource "aws_route53_record" "www_a" {
  zone_id = aws_route53_zone.main.zone_id
  name    = "www.${var.domain_name}"
  type    = "A"

  alias {
    name                   = aws_lb.wordpress.dns_name
    zone_id                = aws_lb.wordpress.zone_id
    evaluate_target_health = true
  }
}

# ==============================================================================
# 4. OUTPUTS
# ==============================================================================
output "namecheap_nameservers" {
  description = "Paste these 4 nameservers into Namecheap Custom DNS for tengdevops.shop"
  value       = aws_route53_zone.main.name_servers
}

output "https_url" {
  description = "Secure WordPress URL"
  value       = "https://${var.domain_name}"
}

