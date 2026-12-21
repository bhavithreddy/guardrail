# GuardRail

Self-healing compliance platform on AWS. The Orders API is the workload it protects.

## 1. Run the app

    python3 -m venv .venv && source .venv/bin/activate
    pip install -r requirements-dev.txt
    python -m pytest -q
    uvicorn app.main:app --reload

Open http://localhost:8000/docs

## 2. Push to a new GitHub repo

    git init -b main && git add . && git commit -m "Orders API and AWS bootstrap"
    gh repo create guardrail --public --source=. --push

The first CI run will fail on the plan job until step 3 is done.

## 3. Bootstrap AWS (once)

Needs AWS CLI credentials with admin rights, Terraform 1.10+ and `gh`.

    cd infra/bootstrap
    SUB=$(gh api repos/{owner}/{repo} --jq '"repo:\(.owner.login)@\(.owner.id)/\(.name)@\(.id)"')
    terraform init
    terraform apply -var="github_sub_prefix=$SUB"
    gh variable set AWS_PLAN_ROLE_ARN --body "$(terraform output -raw plan_role_arn)"
    gh variable set TF_STATE_BUCKET --body "$(terraform output -raw state_bucket)"

Keep `terraform.tfstate` in this folder safe. It is not committed.

## 4. Test the pipeline

    cd ../..
    git checkout -b test-pr && git commit --allow-empty -m "Test plan" && git push -u origin test-pr
    gh pr create --fill

The plan should show one ECR repository to add. Nothing is applied yet.
