import json
import boto3
import logging

# Configure logging
logger = logging.getLogger()
logger.setLevel(logging.INFO)

def lambda_handler(event, context):
    """
    Lambda function to trigger CodePipeline when new code is uploaded to S3
    """
    try:
        # Initialize CodePipeline client
        codepipeline = boto3.client('codepipeline')

        # Get pipeline name from environment variable
        pipeline_name = '${pipeline_name}'

        logger.info(f"Triggering pipeline: {pipeline_name}")

        # Start pipeline execution
        response = codepipeline.start_pipeline_execution(
            name=pipeline_name
        )

        logger.info(f"Pipeline execution started: {response['pipelineExecutionId']}")

        return {
            'statusCode': 200,
            'body': json.dumps({
                'message': 'Pipeline triggered successfully',
                'pipelineExecutionId': response['pipelineExecutionId']
            })
        }

    except Exception as e:
        logger.error(f"Error triggering pipeline: {str(e)}")
        return {
            'statusCode': 500,
            'body': json.dumps({
                'message': 'Error triggering pipeline',
                'error': str(e)
            })
        }
