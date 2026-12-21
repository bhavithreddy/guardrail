package main

import rego.v1

good_ecr := {
	"address": "aws_ecr_repository.orders",
	"type": "aws_ecr_repository",
	"change": {"actions": ["create"], "after": {
		"image_tag_mutability": "IMMUTABLE",
		"image_scanning_configuration": [{"scan_on_push": true}],
		"tags_all": {"project": "guardrail", "env": "dev"},
	}},
}

plan(rcs) := {"resource_changes": rcs, "configuration": {"provider_config": {"aws": {"expressions": {"region": {"constant_value": "ap-south-1"}}}}}}

test_good_plan_passes if {
	count(deny) == 0 with input as plan([good_ecr])
}

test_missing_tag_denied if {
	bad := json.patch(good_ecr, [{"op": "remove", "path": "/change/after/tags_all/env"}])
	count(deny) == 1 with input as plan([bad])
}

test_scan_off_denied if {
	bad := json.patch(good_ecr, [{"op": "replace", "path": "/change/after/image_scanning_configuration/0/scan_on_push", "value": false}])
	count(deny) == 1 with input as plan([bad])
}

test_public_access_block_off_denied if {
	pab := {
		"address": "aws_s3_bucket_public_access_block.x",
		"type": "aws_s3_bucket_public_access_block",
		"change": {"actions": ["create"], "after": {"block_public_acls": false, "block_public_policy": true, "ignore_public_acls": true, "restrict_public_buckets": true}},
	}
	count(deny) == 1 with input as plan([pab])
}

test_bad_region_denied if {
	p := {"resource_changes": [], "configuration": {"provider_config": {"aws": {"expressions": {"region": {"constant_value": "eu-west-3"}}}}}}
	count(deny) == 1 with input as p
}

test_admin_policy_denied if {
	rp := {
		"address": "aws_iam_role_policy.x",
		"type": "aws_iam_role_policy",
		"change": {"actions": ["create"], "after": {"policy": "{\"Statement\":[{\"Effect\":\"Allow\",\"Action\":\"*\",\"Resource\":\"*\"}]}"}},
	}
	count(deny) == 1 with input as plan([rp])
}
