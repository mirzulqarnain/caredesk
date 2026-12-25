# Pulseboard — SP23-BAI-023

CSC418 Assignment 4 runs from the **assignment4** branch of CareDesk. The existing Django application and Assignment 3 pipeline remain on main.

## Instructor evaluation

Edit [RESPONSE_DELAY](https://github.com/mirzulqarnain/caredesk/edit/assignment4/RESPONSE_DELAY) in the root of **assignment4**. Commit a single number from 0 to 5 directly to this branch. The Assignment 4 Jenkins job watches this branch only. Check the page response time panel and HighPageResponseTime notification within ten minutes. Restore 0 after testing.

    git clone --single-branch --branch assignment4 https://github.com/mirzulqarnain/caredesk.git caredesk-a4
    cd caredesk-a4

## Infrastructure

1. After budget approval, launch infra/stack.yml through CloudFormation in ap-southeast-2. Choose a public subnet with an internet gateway in the selected VPC, the MyAWSKey key pair and your current public IPv4 /32 for SSH. Check quotas and account eligibility first. Save the four stack outputs. The m7i-flex.large (2 vCPU, 8 GiB) master has an Elastic IP and the t3.small worker gets a public IP for SSH. TCP 30379, 6443, 9100, 8080 and 9093 have no public ingress rule.
2. Copy the project to ~/a4 on each new Ubuntu machine. On the master run from that directory:
   sudo bash infra/node.sh master MASTER_PRIVATE
   Read /var/lib/rancher/k3s/server/node-token privately as root. On the worker run:
   sudo bash infra/node.sh worker MASTER_PRIVATE
   Supply the join token only at the hidden prompt. Replace MASTER_PRIVATE with the actual private IPv4 address in both commands.
3. Create the public Docker Hub repository zulmir/assignment4-web. On the master run sudo docker login -u zulmir using a scoped write token, then sudo bash infra/deploy.sh and sudo docker logout. Enter the Gmail sender at the prompt. Use a new Gmail app password generated under the exact sender account. Never place the password in Git, a report or chat. The script writes runtime files in /opt/a4-monitor. Re-running monitor.sh restores test routing. The Viewer password is in /opt/a4-monitor/viewer, readable as root.
4. Confirm two Ready nodes and a bound PVC. Run sudo kubectl -n a4 get pods,svc,pvc,hpa -o wide and sudo kubectl top nodes. After at least one minute run python3 infra/verify.py http://MASTER_PRIVATE:30080/. Separately check the Elastic IP from an external network. Use the viewer account for Grafana, with an SSH tunnel for admin work.

## Jenkins

Open a local SSH tunnel to master port 8080, install suggested plugins including Git, Pipeline, GitHub and Credentials Binding, and add username/password credential a4-dockerhub for zulmir and a scoped Docker Hub token. Keep the Jenkins UI private. Create a separate Pipeline job named caredesk-assignment4, paste the reviewed Jenkinsfile into the pipeline script field, and run once to register the trigger. Configure GitHub push events as application/json to http://ELASTIC_IP:8088/github-webhook/ with a shared webhook secret configured on both sides. The build reads RESPONSE_DELAY from assignment4 and uses a reviewed app.py and Dockerfile from /opt/a4-release. Refresh these two files as root after reviewing future code changes. Only grant write access to the designated instructor. Check the first delivery and the commit hash in Jenkins. The rollout token is requested for seven days and may be capped by K3s. Verify access again before grading and renew as needed. Keep cluster admin credentials out of Jenkins.

## Evidence and evaluation

With the delay at 0 and the test receiver active, run sudo bash infra/load.sh | tee load.log on the master. Capture baseline, increased replicas and return to one, plus matching Grafana plots. The test pod stops automatically after scale-up or a bounded timeout. Commit RESPONSE_DELAY as 3 on assignment4, timestamp the push, and record the GitHub delivery, Jenkins rollout, Grafana latency and the firing notification in Gmail. Restore 0 with a second push. Verify the resolved notification, all probe values, and zero delay before running sudo bash infra/receiver.sh evaluation. Enter the instructor address from the assignment. This changes only the notification recipient. Keep services running for grading. The form is https://forms.gle/S97Nvy2MQ3W25mrK9. Never submit admin credentials. Do not delete the stack before evaluation. Stack deletion removes the attached disks and local database data.

## Reproducible checks

On Linux with Python 3.12 and a local redis-server binary, run the following from the project root. The test creates disposable loopback Redis processes, restarts them against a temporary append-only database and reads delay values from temporary copies of the app.

    python3 -m pip install redis==5.2.1 PyYAML promql-parser
    python3 test_app.py -v
    python3 infra/validate.py
    python3 test_redis.py

## Deployment shortcut

After stack creation and Docker Hub repository setup, the following replaces the file transfer, K3s join and deployment in steps 2 and 3. Use Bash with OpenSSH and tar. Verify the SSH fingerprints against the EC2 console. The join token travels through an SSH pipe. Docker and SMTP secrets are prompted in the remote terminal.

    bash infra/bootstrap.sh /path/to/MyAWSKey.pem MASTER_PUBLIC WORKER_PUBLIC

Check the actual sender account against the Gmail app password. Switch the receiver only after the test email has arrived and the test alert has resolved. Enter the exact evaluation address from the brief. Set up the Jenkins job and webhook separately before testing a GitHub push. Open the Jenkins tunnel with:

    ssh -N -i /path/to/MyAWSKey.pem -L 18080:127.0.0.1:8080 ubuntu@MASTER_PUBLIC

The template creates chargeable resources. There is no automated shutdown. Limit the public monitoring window to the grading period. Do not expose the viewer password in the repository, test logs or report.
