package main

import rego.v1

allowed_regions := {"ap-south-1", "us-east-1"}

taggable := {"aws_ecr_repository", "aws_s3_bucket", "aws_lambda_function", "aws_eks_cluster"}

changes contains rc if {
	some rc in input.resource_changes
	not "delete" in rc.change.actions
	not rc.change.actions == ["no-op"]
}

# Rule 1: nobody may turn off S3 public access blocking
deny contains msg if {
	some rc in changes
	rc.type == "aws_s3_bucket_public_access_block"
	some key in ["block_public_acls", "block_public_policy", "ignore_public_acls", "restrict_public_buckets"]
	rc.change.after[key] == false
	msg := sprintf("%s: %s must be true", [rc.address, key])
}

# Rule 2: no public ACLs
deny contains msg if {
	some rc in changes
	rc.type == "aws_s3_bucket_acl"
	rc.change.after.acl in {"public-read", "public-read-write", "authenticated-read"}
	msg := sprintf("%s: public ACL '%s' is not allowed", [rc.address, rc.change.after.acl])
}

# Rule 3: required tags on resources that support them
deny contains msg if {
	some rc in changes
	rc.type in taggable
	some tag in ["project", "env"]
	not rc.change.after.tags_all[tag]
	msg := sprintf("%s: missing required tag '%s'", [rc.address, tag])
}

# Rule 4: AWS provider region must be on the allowed list
deny contains msg if {
	region := input.configuration.provider_config.aws.expressions.region.constant_value
	not region in allowed_regions
	msg := sprintf("region '%s' is not allowed", [region])
}

# Rule 5: ECR repositories must scan on push and use immutable tags
deny contains msg if {
	some rc in changes
	rc.type == "aws_ecr_repository"
	not rc.change.after.image_scanning_configuration[0].scan_on_push
	msg := sprintf("%s: scan_on_push must be true", [rc.address])
}

deny contains msg if {
	some rc in changes
	rc.type == "aws_ecr_repository"
	rc.change.after.image_tag_mutability != "IMMUTABLE"
	msg := sprintf("%s: image tags must be IMMUTABLE", [rc.address])
}

# Rule 6: no IAM policy that allows everything on everything
deny contains msg if {
	some rc in changes
	rc.type in {"aws_iam_policy", "aws_iam_role_policy"}
	doc := json.unmarshal(rc.change.after.policy)
	some stmt in doc.Statement
	stmt.Effect == "Allow"
	"*" in actions(stmt)
	"*" in resources(stmt)
	msg := sprintf("%s: Action * on Resource * is not allowed", [rc.address])
}

actions(stmt) := {stmt.Action} if is_string(stmt.Action)

actions(stmt) := {a | some a in stmt.Action} if is_array(stmt.Action)

resources(stmt) := {stmt.Resource} if is_string(stmt.Resource)

resources(stmt) := {r | some r in stmt.Resource} if is_array(stmt.Resource)
