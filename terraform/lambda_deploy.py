import json
import boto3
import logging
import os

# Configure logging
logger = logging.getLogger()
logger.setLevel(logging.INFO)

def lambda_handler(event, context):
    """
    Lambda function to update Auto Scaling Group when new Docker image is available
    """
    try:
        # Initialize AWS clients
        autoscaling = boto3.client('autoscaling')
        ec2 = boto3.client('ec2')

        # Get configuration from environment variables
        autoscaling_group_name = os.environ.get('AUTOSCALING_GROUP_NAME')
        launch_template_name = os.environ.get('LAUNCH_TEMPLATE_NAME')

        if not autoscaling_group_name or not launch_template_name:
            raise ValueError("AUTOSCALING_GROUP_NAME and LAUNCH_TEMPLATE_NAME must be set")

        logger.info(f"Updating Auto Scaling Group: {autoscaling_group_name}")

        # Get current launch template
        response = ec2.describe_launch_templates(
            LaunchTemplateNames=[launch_template_name]
        )

        if not response['LaunchTemplates']:
            raise ValueError(f"Launch template {launch_template_name} not found")

        current_template = response['LaunchTemplates'][0]
        latest_version = current_template['LatestVersionNumber']

        logger.info(f"Current launch template version: {latest_version}")

        # Create new version of launch template (this will trigger new instances to use latest Docker image)
        new_version_response = ec2.create_launch_template_version(
            LaunchTemplateId=current_template['LaunchTemplateId'],
            SourceVersion=str(latest_version),
            LaunchTemplateData={}
        )

        new_version = new_version_response['LaunchTemplateVersion']['VersionNumber']
        logger.info(f"Created new launch template version: {new_version}")

        # Update Auto Scaling Group to use new version
        autoscaling.update_auto_scaling_group(
            AutoScalingGroupName=autoscaling_group_name,
            LaunchTemplate={
                'LaunchTemplateId': current_template['LaunchTemplateId'],
                'Version': str(new_version)
            }
        )

        logger.info(f"Updated Auto Scaling Group to use version {new_version}")

        # Trigger instance refresh to replace instances
        refresh_response = autoscaling.start_instance_refresh(
            AutoScalingGroupName=autoscaling_group_name,
            Strategy='Rolling',
            Preferences={
                'MinHealthyPercentage': 50,
                'InstanceWarmup': 300
            }
        )

        instance_refresh_id = refresh_response['InstanceRefreshId']
        logger.info(f"Started instance refresh: {instance_refresh_id}")

        return {
            'statusCode': 200,
            'body': json.dumps({
                'message': 'Auto Scaling Group updated successfully',
                'autoscaling_group': autoscaling_group_name,
                'new_template_version': new_version,
                'instance_refresh_id': instance_refresh_id
            })
        }

    except Exception as e:
        logger.error(f"Error updating Auto Scaling Group: {str(e)}")
        return {
            'statusCode': 500,
            'body': json.dumps({
                'message': 'Error updating Auto Scaling Group',
                'error': str(e)
            })
        }
