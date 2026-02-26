import sys
import paramiko

def run_remote_script(host, password, script_file, username="root"):
    ssh = paramiko.SSHClient()
    ssh.set_missing_host_key_policy(paramiko.AutoAddPolicy())
    try:
        ssh.connect(host, username=username, password=password, timeout=10)
        sftp = ssh.open_sftp()
        sftp.put(script_file, "/tmp/script.sh")
        sftp.close()
        
        stdin, stdout, stderr = ssh.exec_command("bash /tmp/script.sh")
        
        for line in iter(stdout.readline, ""):
            print(line, end="")
        
        err = stderr.read().decode()
        if err:
            print("STDERR:", err, file=sys.stderr)
            
        exit_status = stdout.channel.recv_exit_status()
        print(f"\\nCommand exited with status {exit_status}")
    except Exception as e:
        print(f"Error connecting or running command: {e}")
    finally:
        ssh.close()

if __name__ == "__main__":
    host = sys.argv[1]
    password = sys.argv[2]
    script_file = sys.argv[3]
    run_remote_script(host, password, script_file)
