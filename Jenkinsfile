pipeline {
    agent any
    triggers { githubPush() }
    options {
        skipDefaultCheckout()
        disableConcurrentBuilds()
        timeout(time: 25, unit: 'MINUTES')
    }
    parameters {
        string(name: 'TEST_REPO_URL', defaultValue: 'https://github.com/mirzulqarnain/caredesk-selenium-tests..git')
        string(name: 'TEST_GIT_CREDENTIALS_ID', defaultValue: '')
        string(name: 'PUBLIC_APP_URL', defaultValue: '')
        string(name: 'REPORT_FROM', defaultValue: '')
    }
    environment {
        COMPOSE_FILE = 'docker-compose.assignment3.yml'
        CI_PROJECT = 'caredesk_a3_test'
        DEPLOY_PROJECT = 'caredesk_a3'
    }
    stages {
        stage('Fetch app and test code') {
            steps {
                checkout scm
                script {
                    env.COMMIT_EMAIL = sh(returnStdout: true, script: 'git show -s --format=%ce HEAD').trim()
                    env.APP_COMMIT = sh(returnStdout: true, script: 'git rev-parse HEAD').trim()
                    def remote = [url: params.TEST_REPO_URL.trim()]
                    if (params.TEST_GIT_CREDENTIALS_ID.trim()) {
                        remote.credentialsId = params.TEST_GIT_CREDENTIALS_ID.trim()
                    }
                    dir('assignment3-test-code') {
                        deleteDir()
                        checkout changelog: false, poll: false, scm: scmGit(
                            branches: [[name: '*/main']],
                            userRemoteConfigs: [remote]
                        )
                    }
                }
            }
        }
        stage('Selenium tests in Docker') {
            steps {
                sh '''
                    set -eu
                    rm -f assignment3-results/selenium.xml
                    mkdir -p assignment3-results
                    docker build -t "caredesk-a3-selenium:$BUILD_NUMBER" assignment3-test-code
                    A3_SEED_DEMO=True docker compose -p "$CI_PROJECT" --profile test up -d --build --wait --wait-timeout 180
                    docker run --rm --network "${CI_PROJECT}_default" \
                        --user "$(id -u):$(id -g)" \
                        -e APP_URL=http://web:8000 \
                        -e SELENIUM_REMOTE_URL=http://chrome:4444/wd/hub \
                        -v "$WORKSPACE/assignment3-results:/results" \
                        "caredesk-a3-selenium:$BUILD_NUMBER"
                '''
            }
            post {
                always {
                    script {
                        if (fileExists('assignment3-results/selenium.xml')) {
                            def result = junit testResults: 'assignment3-results/selenium.xml'
                            env.TEST_SUMMARY = "Selenium: ${result.totalCount} total, ${result.failCount} failed, ${result.skipCount} skipped."
                            archiveArtifacts artifacts: 'assignment3-results/selenium.xml'
                        }
                    }
                    sh 'docker compose -p "$CI_PROJECT" --profile test down -v --remove-orphans'
                }
            }
        }
        stage('Deploy CareDesk on EC2') {
            steps {
                script {
                    env.A3_PUBLIC_APP_URL = params.PUBLIC_APP_URL.trim() ?: (env.CAREDESK_A3_PUBLIC_URL ?: '').trim()
                    def host = new URI(env.A3_PUBLIC_APP_URL).host
                    if (!host) {
                        error 'Set PUBLIC_APP_URL to the public CareDesk origin.'
                    }
                    env.A3_ALLOWED_HOSTS = host + ',localhost,127.0.0.1'
                }
                withCredentials([
                    string(credentialsId: 'caredesk-a3-django-key', variable: 'A3_SECRET_KEY'),
                    string(credentialsId: 'caredesk-a3-db-password', variable: 'A3_DB_PASSWORD')
                ]) {
                    sh '''
                        set +x
                        set -eu
                        test -n "$A3_SECRET_KEY"
                        test -n "$A3_DB_PASSWORD"
                        A3_BIND_IP=0.0.0.0 A3_PORT=8183 A3_SEED_DEMO=False \
                            docker compose -p "$DEPLOY_PROJECT" up -d --build --wait --wait-timeout 180
                        curl --fail --silent --show-error http://127.0.0.1:8183/health/
                    '''
                }
            }
        }
    }
    post {
        always {
            script {
                def address = env.COMMIT_EMAIL ?: ''
                def reportFrom = params.REPORT_FROM.trim() ?: (env.CAREDESK_A3_REPORT_FROM ?: '').trim()
                def summary = env.TEST_SUMMARY ?: 'Selenium did not finish. See the Jenkins console.'
                if (!(address ==~ /[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+[.][A-Za-z]{2,}/) ||
                    address.toLowerCase().endsWith('@users.noreply.github.com')) {
                    unstable('The checked-out commit has no deliverable committer email.')
                } else if (!reportFrom) {
                    unstable('Set REPORT_FROM to the verified Jenkins SMTP sender address.')
                } else {
                    emailext(
                        from: reportFrom,
                        to: address,
                        subject: "[CareDesk Assignment 3] ${currentBuild.currentResult} #${env.BUILD_NUMBER}",
                        body: """Build result: ${currentBuild.currentResult}
Commit: ${env.APP_COMMIT}
${summary}
Build and test report: ${env.BUILD_URL}
Application: ${env.A3_PUBLIC_APP_URL ?: params.PUBLIC_APP_URL}
"""
                    )
                }
            }
        }
    }
}
