pipeline {
    agent any
    triggers { githubPush() }
    options {
        disableConcurrentBuilds(abortPrevious: true)
        timeout(time: 7, unit: 'MINUTES')
        skipDefaultCheckout()
    }
    environment { IMAGE = 'zulmir/assignment4-web' }
    stages {
        stage('Checkout assignment4') {
            steps {
                deleteDir()
                git branch: 'assignment4', url: 'https://github.com/mirzulqarnain/caredesk.git'
                script {
                    env.TAG = sh(script: 'git rev-parse HEAD', returnStdout: true).trim()
                }
            }
        }
        stage('Build and publish') {
            steps {
                sh '''
                    set -eu
                    test -f RESPONSE_DELAY && test ! -L RESPONSE_DELAY
                    python3 -c 'assert 0 <= float(open("RESPONSE_DELAY").read()) <= 5'
                    echo "Validated delay in range 0 to 5"
                    ctx=$(mktemp -d)
                    trap 'rm -rf "$ctx"' EXIT
                    cp /opt/a4-release/app.py /opt/a4-release/Dockerfile RESPONSE_DELAY "$ctx/"
                    docker build -t "$IMAGE:$TAG" "$ctx"
                '''
                withCredentials([usernamePassword(credentialsId: 'a4-dockerhub-v2', usernameVariable: 'DH_USER', passwordVariable: 'DH_TOKEN')]) {
                    sh '''
                        set +x
                        set -eu
                        export DOCKER_CONFIG="$(mktemp -d)"
                        trap 'rm -f "$DOCKER_CONFIG/config.json"; rmdir "$DOCKER_CONFIG"' EXIT
                        printf %s "$DH_TOKEN" | docker login --username "$DH_USER" --password-stdin
                        docker push "$IMAGE:$TAG"
                    '''
                }
            }
        }
        stage('Roll out and verify') {
            steps {
                sh '''
                    set -eu
                    export KUBECONFIG=/var/lib/jenkins/a4.kubeconfig
                    kubectl -n a4 set image deployment/web web="$IMAGE:$TAG"
                    kubectl -n a4 rollout status deployment/web --timeout=150s
                    curl -fsS --max-time 9 "http://$(hostname -I | cut -d' ' -f1):30080/" | grep -F 'Pulseboard'
                '''
            }
        }
    }
}
