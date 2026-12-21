variable "region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "use_emulator" {
  description = "Use the local AWS emulator"
  type        = bool
  default     = false
}

variable "student_id" {
  description = "Normalized student ID"
  type        = string
  default     = "altsoebar0260102"
}

variable "project" {
  description = "Project tag"
  type        = string
  default     = "barakat-2026-capstone"
}

variable "vpc_cidr" {
  type    = string
  default = "10.0.0.0/16"
}

variable "availability_zones" {
  type    = list(string)
  default = ["us-east-1a", "us-east-1b"]
}
