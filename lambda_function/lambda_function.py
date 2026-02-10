import boto3
import os
from datetime import datetime, timezone
import json

ec2 = boto3.client('ec2')
sns = boto3.client('sns')

def lambda_handler(event, context):

    instance_id = os.environ['EC2_INSTANCE_ID']
    sns_topic = os.environ['SNS_TOPIC_ARN']

    # restart EC2 instance
    try:
        ec2.stop_instances(InstanceIds=[instance_id])

        ec2.get_waiter('instance_stopped').wait(InstanceIds=[instance_id])

        ec2.start_instances(InstanceIds=[instance_id])

        timestamp = datetime.now(timezone.utc).isoformat()
        message = f"EC2 instance {instance_id} has restarted at {timestamp} because of sumo alert"

        print(message)

        sns.publish(TopicArn=sns_topic,
                    Subject='EC2 Restarted',
                    Message=message)

        return {
            'statusCode' : 200,
            'body' : json.dumps({
                'status' :  'success',
                'instance_id' : instance_id
            })
        }
    
    except Exception as e:
        error_msg = f"Error restarting EC2 instance {instance_id} : {e}"

        print(error_msg)

        sns.publish(TopicArn=sns_topic,
                    Subject='EC2 Restarted Failed',
                    Message=error_msg)

        return {
            'statusCode' : 500,
            'body' : json.dumps({
                'status' :  'error',
                'instance_id' : instance_id
            })
        }